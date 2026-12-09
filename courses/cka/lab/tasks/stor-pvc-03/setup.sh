#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-pvc-03
PV=stor-pvc-03-pv

# Clean up a previous run first: Pods, then the namespace (and its claims), then the volume.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS
kubectl delete pv $PV --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
for n in cp1 w1 w2; do
  on_node "$n" "rm -rf /srv/cka/stor-pvc-03" || true
done

# The data lives on w1 only; the volume is pinned to w1 with nodeAffinity.
on_node w1 "mkdir -p /srv/cka/stor-pvc-03 && echo order-history-2026 > /srv/cka/stor-pvc-03/data.txt"

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: v1
kind: PersistentVolume
metadata:
  name: stor-pvc-03-pv
spec:
  capacity:
    storage: 1Gi
  accessModes:
  - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: stor-pvc-03-manual
  hostPath:
    path: /srv/cka/stor-pvc-03
  nodeAffinity:
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values:
          - w1
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: orders-old
  namespace: stor-pvc-03
spec:
  storageClassName: stor-pvc-03-manual
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
EOF
wait_for 60 bash -c '[ "$(kubectl -n stor-pvc-03 get pvc orders-old -o jsonpath="{.status.phase}")" = "Bound" ]'
kubectl -n $NS delete pvc orders-old --timeout=60s >/dev/null
echo "Waiting for the volume to become Released (up to 60s) ..."
wait_for 60 bash -c '[ "$(kubectl get pv stor-pvc-03-pv -o jsonpath="{.status.phase}")" = "Released" ]'
mkdir -p /root/cka-backup/$NS
kubectl get pv $PV -o jsonpath='{.metadata.uid}' >/root/cka-backup/$NS/pv-uid
