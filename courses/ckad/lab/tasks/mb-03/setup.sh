#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-03

fresh_ns $NS

kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: tracking-web
  labels:
    app: tracking-web
spec:
  replicas: 2
  selector:
    matchLabels:
      app: tracking-web
  template:
    metadata:
      labels:
        app: tracking-web
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - name: web
          containerPort: 80
YAML

kubectl -n $NS rollout status deployment/tracking-web --timeout=180s
