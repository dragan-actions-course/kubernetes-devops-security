package main

import rego.v1

# Rule 1: Forbid ':latest' base image tags in Dockerfile
deny contains msg if {
    some i
    input[i].Cmd == "from"
    val := input[i].Value[0]
    endswith(val, ":latest")
    msg := sprintf("Dockerfile must not use ':latest' tag: %s", [val])
}

# Rule 2: Require memory limits on all Deployment containers
deny contains msg if {
    input.kind == "Deployment"
    some c in input.spec.template.spec.containers
    not c.resources.limits.memory
    msg := sprintf("Deployment '%s' container '%s' must define memory limits", [input.metadata.name, c.name])
}


# Rule 3: Dockerfile must not use USER root / 0, and must specify a USER
deny contains msg if {
    is_array(input)
    some cmd in input
    cmd.Cmd == "user"
    cmd.Value[0] in {"root", "0"}
    msg := "Dockerfile must not run as root user"
}

any_user_defined if {
    some cmd in input
    cmd.Cmd == "user"
}

deny contains msg if {
    is_array(input)
    not any_user_defined
    msg := "Dockerfile must specify a non-root USER"
}

# Rule 4: Kubernetes Deployment containers must enforce runAsNonRoot: true
deny contains msg if {
    input.kind == "Deployment"
    some c in input.spec.template.spec.containers
    not c.securityContext.runAsNonRoot == true
    msg := sprintf("Deployment '%s' container '%s' must set securityContext.runAsNonRoot: true", [input.metadata.name, c.name])
}