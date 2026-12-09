#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-09

fresh_ns $NS

# shipment-db: a Redis database on container port 6379 (left unnamed), published by its Service.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shipment-db
  labels:
    app: shipment-db
spec:
  replicas: 1
  selector:
    matchLabels:
      app: shipment-db
  template:
    metadata:
      labels:
        app: shipment-db
    spec:
      containers:
      - name: redis
        image: redis:7
        ports:
        - containerPort: 6379
---
apiVersion: v1
kind: Service
metadata:
  name: shipment-db
  labels:
    app: shipment-db
spec:
  selector:
    app: shipment-db
  ports:
  - port: 6379
    targetPort: 6379
    protocol: TCP
YAML

# rate-card: a second server. shipment-api and label-printer: client applications.
kubectl -n $NS create deployment rate-card --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment rate-card --name=rate-card --port=80 >/dev/null
kubectl -n $NS create deployment shipment-api --image=busybox:1.36 -- sleep 86400 >/dev/null
kubectl -n $NS create deployment label-printer --image=busybox:1.36 -- sleep 86400 >/dev/null

kubectl -n $NS rollout status deployment/shipment-db --timeout=180s
kubectl -n $NS rollout status deployment/rate-card --timeout=180s
kubectl -n $NS rollout status deployment/shipment-api --timeout=180s
kubectl -n $NS rollout status deployment/label-printer --timeout=180s
