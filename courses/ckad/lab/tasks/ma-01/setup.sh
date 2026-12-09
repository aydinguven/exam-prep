#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-01

fresh_ns $NS
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
  labels:
    app: catalog
spec:
  replicas: 2
  selector:
    matchLabels:
      app: catalog
  template:
    metadata:
      labels:
        app: catalog
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: catalog
        image: busybox:1.36
        command: ["sh", "-c", "echo catalog started; sleep 86400"]
YAML

kubectl -n $NS rollout status deployment/catalog --timeout=180s
