#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-06

check "StorageClass xb-06-fast uses provisioner rancher.io/local-path, reclaim policy Retain and WaitForFirstConsumer" bash -c "[ \"\$(kubectl get storageclass xb-06-fast -o jsonpath='{.provisioner} {.reclaimPolicy} {.volumeBindingMode}')\" = 'rancher.io/local-path Retain WaitForFirstConsumer' ] && [ \"\$(kubectl get storageclass xb-06-fast -o jsonpath='{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}')\" != 'true' ]"
check "PVC data is Bound: class xb-06-fast, 1Gi, ReadWriteOnce" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pvc data -o jsonpath='{.status.phase} {.spec.storageClassName} {.spec.resources.requests.storage} {.spec.accessModes[*]}')\" = 'Bound xb-06-fast 1Gi ReadWriteOnce' ]"
check "Pod writer is Running on node w1 with image busybox:1.36" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod writer -o jsonpath='{.status.phase} {.spec.nodeName} {.spec.containers[0].image}')\" = 'Running w1 busybox:1.36' ]"
check "Pod writer mounts the claim data at /data and wrote the file /data/ready" bash -c "[ \"\$(kubectl -n $NS get pod writer -o jsonpath='{.spec.volumes[*].persistentVolumeClaim.claimName}')\" = 'data' ] && [ \"\$(kubectl -n $NS exec writer -- cat /data/ready)\" = 'ok' ]"
