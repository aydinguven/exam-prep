#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-04

fresh_ns $NS

# The Pods carry tier=backend, the Service selects tier=api.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inventory
  labels:
    app: inventory
spec:
  replicas: 2
  selector:
    matchLabels:
      app: inventory
      tier: backend
  template:
    metadata:
      labels:
        app: inventory
        tier: backend
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: inventory
  labels:
    app: inventory
spec:
  selector:
    app: inventory
    tier: api
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/inventory --timeout=180s
