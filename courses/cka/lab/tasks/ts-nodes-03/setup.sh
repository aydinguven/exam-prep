#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-nodes-03

# Whatever happens below, w2 must end up schedulable again.
trap 'kubectl uncordon w2 >/dev/null 2>&1' EXIT

kubectl uncordon w1 >/dev/null 2>&1 || true
fresh_ns "$NS"

# Keep w2 closed while the Pods start, so that all of them land on w1.
kubectl cordon w2 >/dev/null

kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=3 >/dev/null
kubectl -n "$NS" apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache
  labels:
    app: cache
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cache
  template:
    metadata:
      labels:
        app: cache
    spec:
      containers:
      - name: redis
        image: redis:7
        volumeMounts:
        - name: data
          mountPath: /data
      volumes:
      - name: data
        emptyDir: {}
EOF

kubectl -n "$NS" rollout status deployment/web --timeout=180s || exit 1
kubectl -n "$NS" rollout status deployment/cache --timeout=180s || exit 1
kubectl uncordon w2 >/dev/null
