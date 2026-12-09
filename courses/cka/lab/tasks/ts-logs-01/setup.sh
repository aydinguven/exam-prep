#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-logs-01
OUT=/opt/cka/$NS

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default

mkdir -p "$OUT"
rm -f "$OUT/auth-errors.log"
chown -R "$LAB_USER": "$OUT"

# Both containers print a fixed set of 40 lines and then idle, so the logs are
# the same on every run. auth logs 4 ERROR lines (requests 9, 18, 27, 36),
# proxy logs 5 (requests 7, 14, 21, 28, 35).
kubectl -n $NS apply -f - >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: gateway
  labels:
    app: gateway
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: proxy
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      i=1
      while [ "$i" -le 40 ]; do
        if [ $((i % 7)) -eq 0 ]; then
          echo "req=$i level=ERROR msg=upstream_timeout route=/r$i"
        else
          echo "req=$i level=INFO msg=forwarded route=/r$i"
        fi
        i=$((i+1))
      done
      while true; do sleep 3600; done
  - name: auth
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      i=1
      while [ "$i" -le 40 ]; do
        if [ $((i % 9)) -eq 0 ]; then
          echo "req=$i level=ERROR msg=token_expired user=u$i"
        elif [ "$i" -eq 20 ]; then
          echo "req=$i level=INFO msg=no_errors_in_last_minute user=u$i"
        else
          echo "req=$i level=INFO msg=token_ok user=u$i"
        fi
        i=$((i+1))
      done
      while true; do sleep 3600; done
EOF

kubectl -n $NS wait --for=condition=Ready pod/gateway --timeout=120s >/dev/null
if ! wait_for 30 bash -c "[ \"\$(kubectl -n $NS logs gateway -c auth | grep -c ERROR)\" -eq 4 ]"; then
  echo "WARNING: container auth did not produce the expected log lines." >&2
fi
