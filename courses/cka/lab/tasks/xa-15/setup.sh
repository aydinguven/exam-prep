#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-15

# Exactly one node carries the label: w1.
kubectl label nodes --all xa-15/disk- >/dev/null 2>&1 || true
kubectl label node w1 xa-15/disk=ssd --overwrite >/dev/null

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache
  namespace: xa-15
  labels:
    app: cache
spec:
  replicas: 3
  selector:
    matchLabels:
      app: cache
  template:
    metadata:
      labels:
        app: cache
    spec:
      nodeSelector:
        xa-15/disk: nvme
      containers:
        - name: redis
          image: redis:7
          ports:
            - containerPort: 6379
EOF
wait_for 30 bash -c '[ "$(kubectl -n xa-15 get pods -l app=cache --no-headers | wc -l)" -eq 3 ]'
