#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-resources-02
DIR=/opt/ckad/env-resources-02

check "reason.txt contains only the termination reason of container warmer" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/reason.txt)\" = 'OOMKilled' ]"
check "Container warmer of Deployment report-cache has a memory limit of 128Mi" bash -c "[ \"\$(kubectl -n $NS get deploy report-cache -o jsonpath='{.spec.template.spec.containers[?(@.name==\"warmer\")].resources.limits.memory}')\" = '128Mi' ]"
check "The Pod of the newest ReplicaSet is Ready, container warmer has not restarted, and /dev/shm/fill holds all 62914560 bytes" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy report-cache -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '1/1/1' ] && p=\$(kubectl -n $NS get pods -l app=report-cache -o json | jq -r '.items[] | select(.metadata.deletionTimestamp == null) | .metadata.name') && [ -n \"\$p\" ] && [ \"\$(kubectl -n $NS get pod \$p -o jsonpath='{.status.conditions[?(@.type==\"Ready\")].status}/{.status.containerStatuses[?(@.name==\"warmer\")].restartCount}')\" = 'True/0' ] && [ \"\$(kubectl -n $NS exec \$p -c warmer -- stat -c %s /dev/shm/fill)\" = '62914560' ]"
