#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-01

fresh_ns $NS

# The Pods carry tier=backend, the Service selects tier=back-end.
kubectl -n $NS apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
      tier: backend
  template:
    metadata:
      labels:
        app: api
        tier: backend
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: api
  labels:
    app: api
spec:
  selector:
    app: api
    tier: back-end
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
EOF

kubectl -n $NS rollout status deployment/api --timeout=120s
