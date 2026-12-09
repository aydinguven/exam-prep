#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-02

fresh_ns $NS

# Two labels on the Pods, so a Service whose selector is guessed from the name finds nothing.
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
      tier: api
  template:
    metadata:
      labels:
        app: catalog
        tier: api
    spec:
      containers:
      - name: web
        image: httpd:2.4
        ports:
        - containerPort: 80
YAML

kubectl -n $NS rollout status deployment/catalog --timeout=180s
