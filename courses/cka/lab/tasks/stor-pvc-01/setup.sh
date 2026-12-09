#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-pvc-01
PV=stor-pvc-01-pv

# Clean up a previous run first: Pods, then the namespace (and its claim), then the volume.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS
kubectl delete pv $PV --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
for n in cp1 w1 w2; do
  on_node "$n" "rm -rf /srv/cka/stor-pvc-01" || true
done

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: v1
kind: PersistentVolume
metadata:
  name: stor-pvc-01-pv
spec:
  capacity:
    storage: 1Gi
  accessModes:
  - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: stor-pvc-01-manual
  hostPath:
    path: /srv/cka/stor-pvc-01
    type: DirectoryOrCreate
EOF
wait_for 30 bash -c '[ "$(kubectl get pv stor-pvc-01-pv -o jsonpath="{.status.phase}")" = "Available" ]'
