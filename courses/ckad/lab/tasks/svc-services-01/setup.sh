#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-01

fresh_ns $NS

# nginx listens on 80, the Service forwards to 8080.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: orders
  labels:
    app: orders
spec:
  replicas: 2
  selector:
    matchLabels:
      app: orders
  template:
    metadata:
      labels:
        app: orders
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
  name: orders
  labels:
    app: orders
spec:
  selector:
    app: orders
  ports:
  - port: 8080
    targetPort: 8080
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/orders --timeout=180s
