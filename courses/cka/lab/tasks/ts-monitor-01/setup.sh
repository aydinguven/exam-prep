#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-monitor-01
OUT=/opt/cka/$NS

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default

mkdir -p "$OUT"
rm -f "$OUT/top-cpu.txt"
chown -R "$LAB_USER": "$OUT"

# Four busy loops. The CPU limit throttles each one, so usage sits at the limit
# and the order is stable. "indexer" is heavier but does not carry the label.
kubectl -n $NS apply -f - >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: render-east
  labels:
    tier: render
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c", "while true; do :; done"]
    resources:
      requests:
        cpu: 20m
        memory: 8Mi
      limits:
        cpu: 60m
        memory: 32Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: render-north
  labels:
    tier: render
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c", "while true; do :; done"]
    resources:
      requests:
        cpu: 20m
        memory: 8Mi
      limits:
        cpu: 240m
        memory: 32Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: render-west
  labels:
    tier: render
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c", "while true; do :; done"]
    resources:
      requests:
        cpu: 20m
        memory: 8Mi
      limits:
        cpu: 130m
        memory: 32Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: indexer
  labels:
    tier: index
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c", "while true; do :; done"]
    resources:
      requests:
        cpu: 20m
        memory: 8Mi
      limits:
        cpu: 350m
        memory: 32Mi
EOF

kubectl -n $NS wait --for=condition=Ready pod --all --timeout=120s >/dev/null

echo "Waiting for metrics-server to report the new Pods (up to 4 minutes) ..."
if ! wait_for 240 bash -c "[ \"\$(kubectl -n $NS top pod --no-headers | wc -l)\" -eq 4 ] && [ \"\$(kubectl -n $NS top pod --sort-by=cpu --no-headers | head -n1 | awk '{print \$1}')\" = indexer ] && [ \"\$(kubectl -n $NS top pod -l tier=render --sort-by=cpu --no-headers | head -n1 | awk '{print \$1}')\" = render-north ]"; then
  echo "WARNING: metrics did not settle. Check that metrics-server is healthy: kubectl -n kube-system get deploy metrics-server" >&2
fi
