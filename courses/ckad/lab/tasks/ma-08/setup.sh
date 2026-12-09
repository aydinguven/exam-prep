#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-08

fresh_ns $NS
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: storefront-stable
  labels:
    app: storefront
    track: stable
spec:
  replicas: 5
  selector:
    matchLabels:
      app: storefront
      track: stable
  template:
    metadata:
      labels:
        app: storefront
        track: stable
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
  name: storefront
  labels:
    app: storefront
spec:
  selector:
    app: storefront
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/storefront-stable --timeout=180s
