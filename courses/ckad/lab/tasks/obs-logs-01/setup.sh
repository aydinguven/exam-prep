#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-logs-01
DIR=/opt/ckad/obs-logs-01

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# Both containers print a fixed set of lines once and then idle, so the logs are the same
# on every run. web: 12 lines, 2 of them mention DECLINED (decoys). payments: 15 lines,
# 3 with DECLINED (seq 3, 8, 13) and one with "declined" in small letters (seq 10).
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: checkout
  labels:
    app: checkout
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: web
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      i=1
      while [ "$i" -le 12 ]; do
        case "$i" in
          5|11) echo "web seq=$i POST /pay 402 card DECLINED by issuer" ;;
          *) echo "web seq=$i GET /cart 200" ;;
        esac
        i=$((i+1))
      done
      while true; do sleep 3600; done
  - name: payments
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      i=1
      while [ "$i" -le 15 ]; do
        case "$i" in
          3|8|13) echo "payments seq=$i txn=T$((1000+i)) result=DECLINED reason=insufficient_funds" ;;
          10) echo "payments seq=$i txn=T$((1000+i)) result=APPROVED note=card_declined_last_week" ;;
          *) echo "payments seq=$i txn=T$((1000+i)) result=APPROVED" ;;
        esac
        i=$((i+1))
      done
      while true; do sleep 3600; done
YAML

kubectl -n $NS wait --for=condition=Ready pod/checkout --timeout=180s >/dev/null
if ! wait_for 30 bash -c "[ \"\$(kubectl -n $NS logs checkout -c web | wc -l)\" -eq 12 ] && [ \"\$(kubectl -n $NS logs checkout -c payments | grep -c DECLINED)\" -eq 3 ]"; then
  echo "WARNING: the containers did not write the expected log lines. Look at: kubectl -n $NS logs checkout --all-containers" >&2
fi
