#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-strategies-02

fresh_ns $NS

# The stable version and a Service that selects on the shared label only.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout-stable
  labels:
    app: checkout
    track: stable
spec:
  replicas: 5
  selector:
    matchLabels:
      app: checkout
      track: stable
  template:
    metadata:
      labels:
        app: checkout
        track: stable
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
  name: checkout
  labels:
    app: checkout
spec:
  selector:
    app: checkout
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/checkout-stable --timeout=180s
