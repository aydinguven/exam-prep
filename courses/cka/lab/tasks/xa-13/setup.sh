#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-13
rm -rf /opt/cka/xa-13
mkdir -p /opt/cka/xa-13
chown "$LAB_USER": /opt/cka/xa-13

# name tier cpu-limit command
make_pod() {
  cat <<EOF | kubectl apply -f - >/dev/null
apiVersion: v1
kind: Pod
metadata:
  name: $1
  namespace: xa-13
  labels:
    tier: $2
spec:
  nodeSelector:
    kubernetes.io/hostname: w1
  terminationGracePeriodSeconds: 1
  containers:
    - name: app
      image: busybox:1.36
      command: ["sh", "-c", "$4"]
      resources:
        requests:
          cpu: 10m
          memory: 8Mi
        limits:
          cpu: $3
          memory: 32Mi
EOF
}

make_pod audit backend 50m "sleep 86400"
make_pod billing backend 50m "while true; do sleep 0.2; done"
make_pod ledger backend 50m "sleep 86400"
make_pod quotes backend 150m "while true; do :; done"
make_pod render frontend 300m "while true; do :; done"

kubectl -n xa-13 wait --for=condition=Ready pod --all --timeout=180s >/dev/null
echo "Waiting for metrics of the new Pods (up to 150s) ..."
wait_for 150 bash -c 'kubectl -n xa-13 top pod quotes --no-headers | grep -q quotes' \
  || echo "NOTE: metrics are not available yet; kubectl top needs metrics-server to be running"
