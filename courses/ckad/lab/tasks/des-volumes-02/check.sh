#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-02

check "PVC reports asks StorageClass local-path for 500Mi with access mode ReadWriteOnce" bash -c "[ \"\$(kubectl -n $NS get pvc reports -o jsonpath='{.spec.storageClassName}/{.spec.resources.requests.storage}/{.spec.accessModes[*]}')\" = 'local-path/500Mi/ReadWriteOnce' ]"
check "PVC reports is Bound" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get pvc reports -o jsonpath='{.status.phase}')\" = 'Bound' ]"
check "Pod reporter is Running with image busybox:1.36" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod reporter -o jsonpath='{.status.phase}/{.spec.containers[*].image}')\" = 'Running/busybox:1.36' ]"
check "Pod reporter mounts the claim reports at /var/reports" bash -c 'V="$(kubectl -n des-volumes-02 get pod reporter -o jsonpath="{.spec.volumes[?(@.persistentVolumeClaim.claimName==\"reports\")].name}")"; [ -n "$V" ] && [ "$(kubectl -n des-volumes-02 get pod reporter -o jsonpath="{.spec.containers[*].volumeMounts[?(@.mountPath==\"/var/reports\")].name}")" = "$V" ]'
check "The file /var/reports/status.txt on the volume contains \"report store ready\"" wait_for 20 bash -c "[ \"\$(kubectl -n $NS exec reporter -- cat /var/reports/status.txt)\" = 'report store ready' ]"
