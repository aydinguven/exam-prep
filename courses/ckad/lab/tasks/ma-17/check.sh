#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-17

check "PVC invoice-data asks StorageClass local-path for 2Gi with access mode ReadWriteOnce" bash -c "[ \"\$(kubectl -n $NS get pvc invoice-data -o jsonpath='{.spec.storageClassName}/{.spec.resources.requests.storage}/{.spec.accessModes[*]}')\" = 'local-path/2Gi/ReadWriteOnce' ]"
check "PVC invoice-data is Bound" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get pvc invoice-data -o jsonpath='{.status.phase}')\" = 'Bound' ]"
check "Pod invoices is Running with image busybox:1.36" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod invoices -o jsonpath='{.status.phase}/{.spec.containers[*].image}')\" = 'Running/busybox:1.36' ]"
check "Pod invoices mounts the claim invoice-data at /srv/invoices" bash -c "V=\"\$(kubectl -n $NS get pod invoices -o jsonpath='{.spec.volumes[?(@.persistentVolumeClaim.claimName==\"invoice-data\")].name}')\"; [ -n \"\$V\" ] && [ \"\$(kubectl -n $NS get pod invoices -o jsonpath='{.spec.containers[*].volumeMounts[?(@.mountPath==\"/srv/invoices\")].name}')\" = \"\$V\" ]"
check "Inside Pod invoices, /srv/invoices is a mounted volume that can be written to" wait_for 20 bash -c "[ \"\$(kubectl -n $NS exec invoices -- awk '\$2==\"/srv/invoices\"{print \$2}' /proc/mounts)\" = '/srv/invoices' ] && kubectl -n $NS exec invoices -- sh -c 'touch /srv/invoices/.ckad-check && rm /srv/invoices/.ckad-check'"
