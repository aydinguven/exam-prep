#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-strategies-01

fresh_ns $NS

# The live version (blue) and the Service that sends traffic to it.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: blue
  labels:
    app: shop
    version: v1
spec:
  replicas: 3
  selector:
    matchLabels:
      app: shop
      version: v1
  template:
    metadata:
      labels:
        app: shop
        version: v1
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
  name: shop
  labels:
    app: shop
spec:
  selector:
    app: shop
    version: v1
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/blue --timeout=180s
