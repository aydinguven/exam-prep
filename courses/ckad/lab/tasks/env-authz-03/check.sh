#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-authz-03
DIR=/opt/ckad/env-authz-03

check "Namespace env-authz-03 still enforces the restricted Pod Security Standard and Pod ticker exists in it" bash -c "[ \"\$(kubectl get namespace $NS -o jsonpath='{.metadata.labels.pod-security\.kubernetes\.io/enforce}')/\$(kubectl -n $NS get pod ticker -o jsonpath='{.metadata.name}')\" = 'restricted/ticker' ]"
check "Pod ticker is Running and its container is ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod ticker -o jsonpath='{.status.phase}/{.status.containerStatuses[?(@.name==\"ticker\")].ready}')\" = 'Running/true' ]"
check "Pod ticker runs image busybox:1.36 with the command sleep 3600" bash -c "[ \"\$(kubectl -n $NS get pod ticker -o jsonpath='{.spec.containers[?(@.name==\"ticker\")].image} {.spec.containers[?(@.name==\"ticker\")].command[*]}')\" = 'busybox:1.36 sleep 3600' ]"
check "The manifest /opt/ckad/env-authz-03/pod.yaml is accepted by the API server for namespace env-authz-03" kubectl -n $NS apply --dry-run=server -f $DIR/pod.yaml
