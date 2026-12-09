#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-04

fresh_ns $NS

# The Pods carry app=tickets and track=stable. The Service selector also asks for
# release=v2, a label no Pod has, so the Service has no endpoints.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: tickets
  labels:
    app: tickets
spec:
  replicas: 2
  selector:
    matchLabels:
      app: tickets
      track: stable
  template:
    metadata:
      labels:
        app: tickets
        track: stable
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: tickets
  labels:
    app: tickets
spec:
  selector:
    app: tickets
    track: stable
    release: v2
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/tickets --timeout=180s
