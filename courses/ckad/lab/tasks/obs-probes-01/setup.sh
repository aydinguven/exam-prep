#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-01

fresh_ns $NS

# A manifest instead of "kubectl create deployment", so that the container is named "web".
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: storefront
  labels:
    app: storefront
spec:
  replicas: 3
  selector:
    matchLabels:
      app: storefront
  template:
    metadata:
      labels:
        app: storefront
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
YAML

kubectl -n $NS rollout status deployment/storefront --timeout=180s
