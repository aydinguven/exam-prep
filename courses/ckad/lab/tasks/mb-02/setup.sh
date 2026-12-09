#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-02

fresh_ns $NS

kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing-api
  labels:
    app: billing-api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: billing-api
  template:
    metadata:
      labels:
        app: billing-api
    spec:
      containers:
      - name: api
        image: nginx:1.27
        ports:
        - containerPort: 80
YAML

kubectl -n $NS rollout status deployment/billing-api --timeout=180s
