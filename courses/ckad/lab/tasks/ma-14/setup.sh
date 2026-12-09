#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-14

fresh_ns $NS

# Two small web backends. search-api listens on Service port 8080, its container on 80.
# Service ports are unnamed on purpose, so an Ingress backend can only use the port number.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: storefront
  labels:
    app: storefront
spec:
  replicas: 1
  selector:
    matchLabels:
      app: storefront
  template:
    metadata:
      labels:
        app: storefront
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: search-api
  labels:
    app: search-api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: search-api
  template:
    metadata:
      labels:
        app: search-api
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: api
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: storefront
  labels:
    app: storefront
spec:
  selector:
    app: storefront
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
---
apiVersion: v1
kind: Service
metadata:
  name: search-api
  labels:
    app: search-api
spec:
  selector:
    app: search-api
  ports:
  - port: 8080
    targetPort: 80
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/storefront --timeout=180s
kubectl -n $NS rollout status deployment/search-api --timeout=180s
