#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-multi-04

fresh_ns $NS

# The backend and its Service are fine.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inventory
  labels:
    app: inventory
spec:
  replicas: 1
  selector:
    matchLabels:
      app: inventory
  template:
    metadata:
      labels:
        app: inventory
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
  name: inventory
  labels:
    app: inventory
spec:
  selector:
    app: inventory
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
YAML
kubectl -n $NS rollout status deployment/inventory --timeout=180s

# Broken on purpose: the init container waits for a Service name with a typo (inventry).
# Do not wait for this Deployment, it never becomes ready.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: storefront
  labels:
    app: storefront
spec:
  replicas: 2
  selector:
    matchLabels:
      app: storefront
  template:
    metadata:
      labels:
        app: storefront
    spec:
      terminationGracePeriodSeconds: 5
      initContainers:
      - name: wait-for-inventory
        image: busybox:1.36
        command:
        - sh
        - -c
        - until wget -q -T 2 -O /dev/null http://inventry; do echo waiting for the backend; sleep 2; done
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
YAML
