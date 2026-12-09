#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-04

fresh_ns $NS

kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: dispatch-blue
  labels:
    app: dispatch
    version: blue
spec:
  replicas: 3
  selector:
    matchLabels:
      app: dispatch
      version: blue
  template:
    metadata:
      labels:
        app: dispatch
        version: blue
    spec:
      containers:
      - name: dispatch
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: dispatch
  labels:
    app: dispatch
spec:
  selector:
    app: dispatch
    version: blue
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/dispatch-blue --timeout=180s
