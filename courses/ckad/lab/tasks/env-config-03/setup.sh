#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-03

fresh_ns $NS

# The Deployment reads one key through env. Nothing is mounted yet.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: api-settings
data:
  log_level: debug
  app.properties: upstream.timeout=30s
  limits.conf: max_requests=50
  notes.txt: internal-draft
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
spec:
  replicas: 2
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
        env:
        - name: LOG_LEVEL
          valueFrom:
            configMapKeyRef:
              name: api-settings
              key: log_level
YAML

kubectl -n $NS rollout status deployment/api --timeout=180s
