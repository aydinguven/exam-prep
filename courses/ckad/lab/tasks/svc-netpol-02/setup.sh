#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-02

fresh_ns $NS

# inventory: nginx on container port 80, published by its Service on 8080.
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
  template:
    metadata:
      labels:
        app: inventory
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
  name: inventory
  labels:
    app: inventory
spec:
  selector:
    app: inventory
  ports:
  - port: 8080
    targetPort: 80
    protocol: TCP
YAML

# pricing: a second backend. gateway: the client application.
kubectl -n $NS create deployment pricing --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment pricing --name=pricing --port=80 >/dev/null
kubectl -n $NS create deployment gateway --image=busybox:1.36 -- sleep 86400 >/dev/null

kubectl -n $NS rollout status deployment/inventory --timeout=180s
kubectl -n $NS rollout status deployment/pricing --timeout=180s
kubectl -n $NS rollout status deployment/gateway --timeout=180s
