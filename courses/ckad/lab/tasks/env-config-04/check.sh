#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-04

# envref <variable> <jsonpath below valueFrom> <expected>: the env entry of container api reads from there
ENVREF='[ "$(kubectl -n env-config-04 get deployment api -o jsonpath="{.spec.template.spec.containers[?(@.name==\"api\")].env[?(@.name==\"$1\")].valueFrom.$2}" 2>/dev/null)" = "$3" ]'

check "POD_NAME comes from the Pod field metadata.name" bash -c "$ENVREF" envref POD_NAME fieldRef.fieldPath metadata.name
check "POD_NAMESPACE comes from the Pod field metadata.namespace" bash -c "$ENVREF" envref POD_NAMESPACE fieldRef.fieldPath metadata.namespace
check "NODE_NAME comes from the Pod field spec.nodeName" bash -c "$ENVREF" envref NODE_NAME fieldRef.fieldPath spec.nodeName
check "MEMORY_LIMIT comes from the memory limit of the container api" bash -c "$ENVREF" envref MEMORY_LIMIT resourceFieldRef.resource limits.memory
check "In a running Pod of the Deployment, POD_NAME equals the name of that Pod" wait_for 90 bash -c 'P="$(kubectl -n env-config-04 get pods -l app=api --field-selector=status.phase=Running --sort-by=.metadata.creationTimestamp -o jsonpath="{.items[-1:].metadata.name}")"; [ -n "$P" ] && [ "$(kubectl -n env-config-04 exec "$P" -c api -- printenv POD_NAME)" = "$P" ]'
