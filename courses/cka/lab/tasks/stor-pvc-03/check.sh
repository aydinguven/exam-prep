#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-pvc-03
K="kubectl -n $NS"
P="kubectl get pv stor-pvc-03-pv -o"

check "PVC orders is Bound to PV stor-pvc-03-pv" wait_for 20 bash -c "[ \"\$($K get pvc orders -o jsonpath='{.status.phase}/{.spec.volumeName}')\" = 'Bound/stor-pvc-03-pv' ]"
check "PV stor-pvc-03-pv is Bound, is the original object and still has the reclaim policy Retain" bash -c "[ -s /root/cka-backup/$NS/pv-uid ] && [ \"\$($P jsonpath='{.metadata.uid}')\" = \"\$(cat /root/cka-backup/$NS/pv-uid)\" ] && [ \"\$($P jsonpath='{.status.phase}/{.spec.persistentVolumeReclaimPolicy}')\" = 'Bound/Retain' ]"
check "Pod reader is Running" wait_for 30 bash -c "[ \"\$($K get pod reader -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "Pod reader can read the old data in /restore/data.txt" bash -c "$K exec reader -- cat /restore/data.txt | grep -q 'order-history-2026'"
