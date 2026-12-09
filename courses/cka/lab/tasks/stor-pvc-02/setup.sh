#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-pvc-02
PV=stor-pvc-02-pv

# Clean up a previous run first: Pods, then the namespace (and its claim), then the volume.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS
kubectl delete pv $PV --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
for n in cp1 w1 w2; do
  on_node "$n" "rm -rf /srv/cka/stor-pvc-02" || true
done

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: v1
kind: PersistentVolume
metadata:
  name: stor-pvc-02-pv
spec:
  capacity:
    storage: 2Gi
  accessModes:
  - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  hostPath:
    path: /srv/cka/stor-pvc-02
    type: DirectoryOrCreate
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: logs
  namespace: stor-pvc-02
spec:
  storageClassName: ""
  accessModes:
  - ReadWriteMany
  resources:
    requests:
      storage: 1Gi
EOF
wait_for 30 bash -c '[ "$(kubectl get pv stor-pvc-02-pv -o jsonpath="{.status.phase}")" = "Available" ]'
mkdir -p /root/cka-backup/$NS
kubectl get pv $PV -o jsonpath='{.metadata.uid}' >/root/cka-backup/$NS/pv-uid
