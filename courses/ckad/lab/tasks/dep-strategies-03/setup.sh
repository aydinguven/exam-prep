#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-strategies-03

fresh_ns $NS

kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ledger
  labels:
    app: ledger
spec:
  replicas: 3
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  selector:
    matchLabels:
      app: ledger
  template:
    metadata:
      labels:
        app: ledger
    spec:
      containers:
      - name: app
        image: nginx:1.27
        env:
        - name: SCHEMA_VERSION
          value: "1"
        ports:
        - containerPort: 80
YAML

kubectl -n $NS rollout status deployment/ledger --timeout=180s
