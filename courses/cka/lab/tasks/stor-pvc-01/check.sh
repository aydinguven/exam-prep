#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-pvc-01
K="kubectl -n $NS"

check "PVC data is Bound to PV stor-pvc-01-pv" wait_for 20 bash -c "[ \"\$($K get pvc data -o jsonpath='{.status.phase}/{.spec.volumeName}')\" = 'Bound/stor-pvc-01-pv' ]"
check "PVC data requests 500Mi with access mode ReadWriteOnce" bash -c "[ \"\$($K get pvc data -o jsonpath='{.spec.resources.requests.storage}/{.spec.accessModes[*]}')\" = '500Mi/ReadWriteOnce' ]"
check "Pod app is Running" wait_for 30 bash -c "[ \"\$($K get pod app -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "Pod app mounts the claim data at /usr/share/nginx/html" bash -c 'V="$(kubectl -n stor-pvc-01 get pod app -o jsonpath="{.spec.volumes[?(@.persistentVolumeClaim.claimName==\"data\")].name}")"; [ -n "$V" ] && [ "$(kubectl -n stor-pvc-01 get pod app -o jsonpath="{.spec.containers[0].volumeMounts[?(@.mountPath==\"/usr/share/nginx/html\")].name}")" = "$V" ]'
