#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-workloads-05
S="kubectl -n $NS get statefulset queue -o"

check "Service queue is headless and selects app=queue" bash -c "[ \"\$(kubectl -n $NS get service queue -o jsonpath='{.spec.clusterIP}/{.spec.selector.app}')\" = 'None/queue' ]"
check "StatefulSet queue has serviceName queue, 2 replicas and image redis:7" bash -c "[ \"\$($S jsonpath='{.spec.serviceName}/{.spec.replicas}/{.spec.template.spec.containers[0].image}')\" = 'queue/2/redis:7' ]"
check "The claim template data asks StorageClass local-path for 100Mi" bash -c '[ "$(kubectl -n des-workloads-05 get statefulset queue -o jsonpath="{.spec.volumeClaimTemplates[?(@.metadata.name==\"data\")].spec.storageClassName}/{.spec.volumeClaimTemplates[?(@.metadata.name==\"data\")].spec.resources.requests.storage}")" = "local-path/100Mi" ]'
check "The container mounts the volume data at /data" bash -c '[ "$(kubectl -n des-workloads-05 get statefulset queue -o jsonpath="{.spec.template.spec.containers[0].volumeMounts[?(@.name==\"data\")].mountPath}")" = "/data" ]'
# Waits only when the StatefulSet exists, so that a check on an empty namespace answers at once.
check "Pods queue-0 and queue-1 are ready" bash -c 'kubectl -n des-workloads-05 get statefulset queue >/dev/null 2>&1 || exit 1; wait_for 180 bash -c "[ \"\$(kubectl -n des-workloads-05 get statefulset queue -o jsonpath={.status.readyReplicas})\" = 2 ]" && kubectl -n des-workloads-05 get pod queue-0 queue-1'
check "PersistentVolumeClaims data-queue-0 and data-queue-1 are Bound" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pvc data-queue-0 data-queue-1 -o jsonpath='{.items[*].status.phase}')\" = 'Bound Bound' ]"
