#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-logs-02
DIR=/opt/ckad/obs-logs-02

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# settlement looks healthy for 25 seconds, writes one FATAL line to stderr and exits with
# code 3, on every run. While a new instance is in its first 25 seconds, the line is only
# in the log of the previous instance.
# quotes: 2 replicas that each print the same 40 lines once and then idle.
# rates: a decoy with another label and other lines.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: settlement
  labels:
    app: settlement
spec:
  terminationGracePeriodSeconds: 1
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sh", "-c"]
    args:
    - |
      echo "settlement worker starting"
      echo "loaded 128 pending transfers"
      echo "connecting to clearing house"
      sleep 25
      echo "FATAL batch aborted: clearing house rejected the file, code=CH-4417" >&2
      exit 3
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: quotes
  labels:
    app: quotes
spec:
  replicas: 2
  selector:
    matchLabels:
      app: quotes
  template:
    metadata:
      labels:
        app: quotes
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: quotes
        image: busybox:1.36
        command: ["sh", "-c"]
        args:
        - |
          i=1
          while [ "$i" -le 40 ]; do
            echo "quote seq=$i symbol=SYM$((i % 5)) price=$((100 + i))"
            i=$((i+1))
          done
          while true; do sleep 3600; done
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: rates
  labels:
    app: rates
spec:
  replicas: 1
  selector:
    matchLabels:
      app: rates
  template:
    metadata:
      labels:
        app: rates
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: rates
        image: busybox:1.36
        command: ["sh", "-c"]
        args:
        - |
          i=1
          while [ "$i" -le 40 ]; do
            echo "rate seq=$i pair=EURUSD value=1.0$((i % 10))"
            i=$((i+1))
          done
          while true; do sleep 3600; done
YAML

kubectl -n $NS rollout status deployment/quotes --timeout=180s
kubectl -n $NS rollout status deployment/rates --timeout=180s

# Broken on purpose: do not wait for settlement to be ready, only for its first restart.
echo "Waiting for the first crash of Pod settlement (up to 2 minutes) ..."
if ! wait_for 120 bash -c "kubectl -n $NS get pod settlement -o jsonpath='{.status.containerStatuses[0].restartCount}' | grep -q '[1-9]'"; then
  echo "WARNING: the container of Pod settlement has not restarted yet. Look at: kubectl -n $NS get pods" >&2
fi
if ! wait_for 30 bash -c "[ \"\$(kubectl -n $NS logs -l app=quotes --tail=-1 | wc -l)\" -eq 80 ]"; then
  echo "WARNING: the quotes Pods did not write 40 lines each. Look at: kubectl -n $NS logs -l app=quotes --tail=-1" >&2
fi
