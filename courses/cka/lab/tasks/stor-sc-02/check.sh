#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-sc-02
K="kubectl -n $NS"

check "PVC cache requests 1Gi from StorageClass local-path" bash -c "[ \"\$($K get pvc cache -o jsonpath='{.spec.resources.requests.storage}/{.spec.storageClassName}')\" = '1Gi/local-path' ]"
check "PVC cache is Bound" wait_for 30 bash -c "[ \"\$($K get pvc cache -o jsonpath='{.status.phase}')\" = 'Bound' ]"
check "Its PersistentVolume was provisioned by rancher.io/local-path" bash -c "V=\"\$($K get pvc cache -o jsonpath='{.spec.volumeName}')\"; [ -n \"\$V\" ] && [ \"\$(kubectl get pv \"\$V\" -o jsonpath='{.metadata.annotations.pv\.kubernetes\.io/provisioned-by}')\" = 'rancher.io/local-path' ]"
check "Pod cache-pod is Running" wait_for 30 bash -c "[ \"\$($K get pod cache-pod -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "File /cache/state in the Pod contains warm" bash -c "[ \"\$($K exec cache-pod -- cat /cache/state)\" = 'warm' ]"
