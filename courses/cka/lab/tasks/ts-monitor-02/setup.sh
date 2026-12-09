#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-monitor-02

fresh_ns $NS

# The warmer container builds a 32 MiB string in memory (16 bytes doubled 21 times)
# and then idles. Its 20Mi limit is too small, so the kernel kills it.
kubectl -n $NS apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ledger
  labels:
    app: ledger
spec:
  replicas: 1
  selector:
    matchLabels:
      app: ledger
  template:
    metadata:
      labels:
        app: ledger
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: api
        image: nginx:1.27
        resources:
          requests:
            cpu: 20m
            memory: 32Mi
          limits:
            memory: 64Mi
      - name: warmer
        image: busybox:1.36
        command: ["sh", "-c"]
        args:
        - |
          echo "warming cache"
          x=0123456789abcdef
          i=0
          while [ "$i" -lt 21 ]; do x="$x$x"; i=$((i+1)); done
          echo "cache warm"
          while true; do sleep 3600; done
        resources:
          requests:
            cpu: 20m
            memory: 8Mi
          limits:
            memory: 20Mi
EOF

echo "Waiting for the fault to show (up to 2 minutes) ..."
if ! wait_for 120 bash -c "kubectl -n $NS get pods -l app=ledger -o jsonpath='{.items[*].status.containerStatuses[*].lastState.terminated.reason} {.items[*].status.containerStatuses[*].state.terminated.reason}' | grep -q OOMKilled"; then
  echo "WARNING: the container was not OOMKilled within 2 minutes. Look at: kubectl -n $NS describe pod -l app=ledger" >&2
fi
