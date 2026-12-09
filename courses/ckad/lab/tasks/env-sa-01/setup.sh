#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-sa-01

fresh_ns $NS

# Two workloads under the default ServiceAccount, both with the token mounted.
# The short grace period lets replaced Pods disappear quickly (sleep ignores SIGTERM).
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ledger
  labels:
    app: ledger
spec:
  replicas: 2
  selector:
    matchLabels:
      app: ledger
  template:
    metadata:
      labels:
        app: ledger
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: ledger
        image: busybox:1.36
        command: ["sleep", "86400"]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache
  labels:
    app: cache
spec:
  replicas: 2
  selector:
    matchLabels:
      app: cache
  template:
    metadata:
      labels:
        app: cache
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: cache
        image: busybox:1.36
        command: ["sleep", "86400"]
YAML

kubectl -n $NS rollout status deployment/ledger --timeout=180s
kubectl -n $NS rollout status deployment/cache --timeout=180s
