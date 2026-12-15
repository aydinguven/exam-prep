#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-04
PV=des-volumes-04-pv
K="kubectl -n $NS"

check "PersistentVolume des-volumes-04-pv offers 1Gi, ReadWriteOnce, class des-volumes-04-manual and reclaim policy Retain" bash -c "[ \"\$(kubectl get pv $PV -o jsonpath='{.spec.capacity.storage}/{.spec.accessModes[*]}/{.spec.storageClassName}/{.spec.persistentVolumeReclaimPolicy}')\" = '1Gi/ReadWriteOnce/des-volumes-04-manual/Retain' ]"
check "PersistentVolume des-volumes-04-pv is a hostPath volume on /var/tmp/des-volumes-04" bash -c "[ \"\$(kubectl get pv $PV -o jsonpath='{.spec.hostPath.path}')\" = '/var/tmp/des-volumes-04' ]"
check "PVC archive requests 500Mi with access mode ReadWriteOnce" bash -c "[ \"\$($K get pvc archive -o jsonpath='{.spec.resources.requests.storage}/{.spec.accessModes[*]}')\" = '500Mi/ReadWriteOnce' ]"
check "PVC archive is Bound to PersistentVolume des-volumes-04-pv" wait_for 30 bash -c "[ \"\$($K get pvc archive -o jsonpath='{.status.phase}/{.spec.volumeName}')\" = 'Bound/des-volumes-04-pv' ]"
check "Pod archiver is Running with image busybox:1.36" wait_for 60 bash -c "[ \"\$($K get pod archiver -o jsonpath='{.status.phase}/{.spec.containers[*].image}')\" = 'Running/busybox:1.36' ]"
check "Pod archiver mounts the claim archive at /archive" bash -c 'V="$(kubectl -n des-volumes-04 get pod archiver -o jsonpath="{.spec.volumes[?(@.persistentVolumeClaim.claimName==\"archive\")].name}")"; [ -n "$V" ] && [ "$(kubectl -n des-volumes-04 get pod archiver -o jsonpath="{.spec.containers[*].volumeMounts[?(@.mountPath==\"/archive\")].name}")" = "$V" ]'
