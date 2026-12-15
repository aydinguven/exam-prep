#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-selfheal-04
S="kubectl -n $NS get statefulset cache -o"

check "Service cache is headless and selects app=cache" bash -c "[ \"\$(kubectl -n $NS get service cache -o jsonpath='{.spec.clusterIP}/{.spec.selector.app}')\" = 'None/cache' ]"
check "StatefulSet cache has serviceName cache, 2 replicas and image redis:7" bash -c "[ \"\$($S jsonpath='{.spec.serviceName}/{.spec.replicas}/{.spec.template.spec.containers[0].image}')\" = 'cache/2/redis:7' ]"
check "The claim template data asks StorageClass local-path for 100Mi" bash -c '[ "$(kubectl -n work-selfheal-04 get statefulset cache -o jsonpath="{.spec.volumeClaimTemplates[?(@.metadata.name==\"data\")].spec.storageClassName}/{.spec.volumeClaimTemplates[?(@.metadata.name==\"data\")].spec.resources.requests.storage}")" = "local-path/100Mi" ]'
check "The container mounts the volume data at /data" bash -c '[ "$(kubectl -n work-selfheal-04 get statefulset cache -o jsonpath="{.spec.template.spec.containers[0].volumeMounts[?(@.name==\"data\")].mountPath}")" = "/data" ]'
# Waits only when the StatefulSet exists, so that a check on an empty namespace answers at once.
check "Pods cache-0 and cache-1 are ready" bash -c 'kubectl -n work-selfheal-04 get statefulset cache >/dev/null 2>&1 || exit 1; wait_for 180 bash -c "[ \"\$(kubectl -n work-selfheal-04 get statefulset cache -o jsonpath={.status.readyReplicas})\" = 2 ]" && kubectl -n work-selfheal-04 get pod cache-0 cache-1'
check "PersistentVolumeClaims data-cache-0 and data-cache-1 are Bound" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pvc data-cache-0 data-cache-1 -o jsonpath='{.items[*].status.phase}')\" = 'Bound Bound' ]"
