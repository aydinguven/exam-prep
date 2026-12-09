#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-10

fresh_ns $NS
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: restock
  labels:
    app: restock
spec:
  replicas: 2
  selector:
    matchLabels:
      app: restock
  template:
    metadata:
      labels:
        app: restock
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: restock
        image: busybox:1.36
        command: ["sh", "-c", "echo restock started; sleep 86400"]
YAML

kubectl -n $NS rollout status deployment/restock --timeout=180s
