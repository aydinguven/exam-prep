#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-01

fresh_ns $NS

# A plain Deployment without any configuration. The user adds the ConfigMap and the variables.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout
  labels:
    app: checkout
spec:
  replicas: 2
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
YAML

kubectl -n $NS rollout status deployment/checkout --timeout=180s
