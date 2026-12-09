#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-security-01
POD=report-writer

check "Pod report-writer is Running with image busybox:1.36" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pod $POD -o jsonpath='{.status.phase}/{.spec.containers[*].image}')\" = 'Running/busybox:1.36' ]"
check "The process in the container has UID 1500 and primary GID 2500 (id -u, id -g)" bash -c "[ \"\$(kubectl -n $NS exec $POD -- sh -c 'echo \$(id -u)/\$(id -g)')\" = '1500/2500' ]"
check "The Pod's securityContext sets fsGroup 3500" bash -c "[ \"\$(kubectl -n $NS get pod $POD -o jsonpath='{.spec.securityContext.fsGroup}')\" = '3500' ]"
check "The volume mounted at /data/out is an emptyDir" bash -c "n=\$(kubectl -n $NS get pod $POD -o jsonpath='{.spec.containers[*].volumeMounts[?(@.mountPath==\"/data/out\")].name}'); [ -n \"\$n\" ] && kubectl -n $NS get pod $POD -o jsonpath='{.spec.volumes[?(@.emptyDir)].name}' | tr ' ' '\n' | grep -qxF -- \"\$n\""
check "Inside the container /data/out belongs to group 3500" bash -c "[ \"\$(kubectl -n $NS exec $POD -- stat -c %g /data/out)\" = '3500' ]"
