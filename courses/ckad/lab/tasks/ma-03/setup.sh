#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-03

fresh_ns $NS
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout
  labels:
    app: checkout
spec:
  replicas: 4
  selector:
    matchLabels:
      app: checkout
  template:
    metadata:
      labels:
        app: checkout
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
YAML

kubectl -n $NS rollout status deployment/checkout --timeout=180s
