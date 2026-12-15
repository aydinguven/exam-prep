#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-04

fresh_ns $NS
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: api
        image: nginx:1.27
        resources:
          requests:
            memory: 64Mi
          limits:
            memory: 128Mi
YAML
kubectl -n $NS rollout status deployment/api --timeout=180s
