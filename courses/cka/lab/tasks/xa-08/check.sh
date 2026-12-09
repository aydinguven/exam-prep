#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "PersistentVolume xa-08-pv has 1Gi, ReadWriteOnce and storage class xa-08-manual" bash -c '[ "$(kubectl get pv xa-08-pv -o jsonpath="{.spec.capacity.storage}/{.spec.accessModes[*]}/{.spec.storageClassName}")" = "1Gi/ReadWriteOnce/xa-08-manual" ]'
check "PersistentVolume xa-08-pv uses hostPath /opt/cka/xa-08 with reclaim policy Retain" bash -c '[ "$(kubectl get pv xa-08-pv -o jsonpath="{.spec.hostPath.path}:{.spec.persistentVolumeReclaimPolicy}" | sed "s#/:#:#")" = "/opt/cka/xa-08:Retain" ]'
check "PersistentVolumeClaim data requests 500Mi and is Bound to xa-08-pv" bash -c '[ "$(kubectl -n xa-08 get pvc data -o jsonpath="{.spec.resources.requests.storage}/{.status.phase}/{.spec.volumeName}")" = "500Mi/Bound/xa-08-pv" ]'
check "Pod store runs nginx:1.27 on w1 and uses claim data" bash -c '[ "$(kubectl -n xa-08 get pod store -o jsonpath="{.status.phase}/{.spec.nodeName}/{.spec.containers[0].image}/{.spec.volumes[*].persistentVolumeClaim.claimName}")" = "Running/w1/nginx:1.27/data" ]'
check "The content of the node directory is visible at /usr/share/nginx/html in the Pod" bash -c 'kubectl -n xa-08 exec store -- cat /usr/share/nginx/html/index.html | grep -q "xa-08 volume data"'
