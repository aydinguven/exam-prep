#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-09

fresh_ns $NS

# One backend Pod with two HTTP listeners (8080 and 9090) and two client Pods.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: orders-api
  labels:
    app: orders-api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: orders-api
  template:
    metadata:
      labels:
        app: orders-api
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: api
        image: busybox:1.36
        command: ["sh", "-c", "mkdir -p /www && echo orders-ok > /www/index.html && (httpd -f -p 9090 -h /www &) && exec httpd -f -p 8080 -h /www"]
        ports:
        - containerPort: 8080
        - containerPort: 9090
        readinessProbe:
          tcpSocket:
            port: 8080
          periodSeconds: 2
---
apiVersion: v1
kind: Service
metadata:
  name: orders-api
  labels:
    app: orders-api
spec:
  selector:
    app: orders-api
  ports:
  - name: http
    port: 8080
    targetPort: 8080
    protocol: TCP
  - name: admin
    port: 9090
    targetPort: 9090
    protocol: TCP
---
apiVersion: v1
kind: Pod
metadata:
  name: checkout
  labels:
    app: checkout
    access: orders
spec:
  terminationGracePeriodSeconds: 2
  containers:
  - name: client
    image: busybox:1.36
    command: ["sleep", "86400"]
---
apiVersion: v1
kind: Pod
metadata:
  name: newsletter
  labels:
    app: newsletter
spec:
  terminationGracePeriodSeconds: 2
  containers:
  - name: client
    image: busybox:1.36
    command: ["sleep", "86400"]
YAML

kubectl -n $NS rollout status deployment/orders-api --timeout=180s
kubectl -n $NS wait --for=condition=Ready pod/checkout pod/newsletter --timeout=180s >/dev/null
