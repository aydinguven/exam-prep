#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-pvc-02
K="kubectl -n $NS"
P="kubectl get pv stor-pvc-02-pv -o"

check "PVC logs is Bound to PV stor-pvc-02-pv" wait_for 20 bash -c "[ \"\$($K get pvc logs -o jsonpath='{.status.phase}/{.spec.volumeName}')\" = 'Bound/stor-pvc-02-pv' ]"
check "The bound PVC logs still requests 1Gi" bash -c "[ \"\$($K get pvc logs -o jsonpath='{.status.phase}/{.spec.resources.requests.storage}')\" = 'Bound/1Gi' ]"
check "PV stor-pvc-02-pv is Bound, is the original object and still has 2Gi and only ReadWriteOnce" bash -c "[ -s /root/cka-backup/$NS/pv-uid ] && [ \"\$($P jsonpath='{.metadata.uid}')\" = \"\$(cat /root/cka-backup/$NS/pv-uid)\" ] && [ \"\$($P jsonpath='{.status.phase}/{.spec.capacity.storage}/{.spec.accessModes[*]}')\" = 'Bound/2Gi/ReadWriteOnce' ]"
