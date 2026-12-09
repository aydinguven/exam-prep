#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-15

fresh_ns $NS

# 3 replicas without any resources. A short grace period lets a rollout replace them fast.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing
  labels:
    app: billing
spec:
  replicas: 3
  selector:
    matchLabels:
      app: billing
  template:
    metadata:
      labels:
        app: billing
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: billing
        image: busybox:1.36
        command: ["sh", "-c", "echo billing started; sleep 86400"]
YAML

kubectl -n $NS rollout status deployment/billing --timeout=180s
