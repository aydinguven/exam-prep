#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-14

check "PVC data is Bound to PersistentVolume xb-14-pv" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pvc data -o jsonpath='{.status.phase} {.spec.volumeName}')\" = 'Bound xb-14-pv' ]"
check "PersistentVolume xb-14-pv is Bound and still 1Gi, ReadWriteOnce, without a StorageClass" bash -c "[ \"\$(kubectl get pv xb-14-pv -o jsonpath='{.status.phase} {.spec.capacity.storage} {.spec.accessModes[*]} [{.spec.storageClassName}] {.spec.hostPath.path}')\" = 'Bound 1Gi ReadWriteOnce [] /opt/cka-data/xb-14' ]"
check "Pod app is Running with the claim data mounted at /data" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod app -o jsonpath='{.status.phase} {.spec.containers[0].image} {.spec.volumes[*].persistentVolumeClaim.claimName}')\" = 'Running busybox:1.36 data' ] && kubectl -n $NS exec app -- test -s /data/started.log"
