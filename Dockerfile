# Stage 1: Build the application JAR
FROM maven:3.9-eclipse-temurin-8 AS builder
WORKDIR /app

# Copy dependency definitions and download dependencies first (optimizes caching)
# go-offline: Ensures the build does not halt if dependency:go-offline hits transient metadata
# resolution issues, while still populating Docker's cache layer with the majority of heavy dependencies.
# -B stands for --batch-mode.It prevents Maven from pausing to ask for user input (e.g., when a plugin asks for confirmation).
# By default, Maven continuously redraws terminal lines to show download progress bars (e.g., 10KB/100KB...). In headless environments like Docker builds or CI/CD pipelines, this floods the console with thousands of redundant progress lines. -B disables the download animations and outputs simple, sequential log entries instead.
COPY pom.xml .

RUN mvn -f pom.xml dependency:go-offline -B -Dhttps.protocols=TLSv1.2
# Maven needs src/main/java present on disk before running package.
COPY src ./src

# It tells Maven to download all the project's dependencies, plugins, 
# and extensions specified in the pom.xml file ahead of time, preparing the environment to run completely "offline."
# By copying only the pom.xml and running go-offline before copying actual Java source files,
# Docker caches all downloaded libraries into its own isolated layer
# clean: Deletes the target/ directory where previous build outputs, compiled .class files, 
# and cached artifacts are stored. This prevents stale files or outdated code from lingering in your new build.
# package: Executes the standard Maven build lifecycle sequentially up through the packaging phase.
# deploy: Deploys the built package to the repository (local or remote, defined in pom.xml file), which is then used to resolve dependencies for other modules.
# -DskipTests: Bypasses running unit and integration tests during the build. 
# This is standard practice in Docker builds because container build environments lack live databases
# or external services required by tests, and skipping them speeds up the image creation process.

RUN mvn -f pom.xml -B clean package -DskipTests

# Stage 2: Run the application on a lean runtime image
FROM eclipse-temurin:8-jre-jammy

# Create the system group and user
RUN groupadd --gid 1000 appuser \
    && useradd --uid 1000 --gid 1000 -m -d /home/appuser -s /bin/bash appuser

# Set working directory and assign ownership
WORKDIR /app


RUN chown -R appuser:appuser /app

# Switch to the non-root user
USER appuser

# Copy only the built executable jar from the builder stage
COPY --from=builder --chown=appuser:appuser /app/target/*.jar app.jar

# Expose the default Spring Boot port
EXPOSE 8080

# Run the jar file
ENTRYPOINT ["java", "-jar", "app.jar"]
