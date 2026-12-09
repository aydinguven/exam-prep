#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-02

fresh_ns $NS

# httpd listens on 80. The Service forwards to 8080, where nothing listens.
kubectl -n $NS apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
  labels:
    app: shop
spec:
  replicas: 2
  selector:
    matchLabels:
      app: shop
  template:
    metadata:
      labels:
        app: shop
    spec:
      containers:
      - name: httpd
        image: httpd:2.4
        ports:
        - name: web
          containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: shop
  labels:
    app: shop
spec:
  selector:
    app: shop
  ports:
  - name: http
    port: 8080
    targetPort: 8080
    protocol: TCP
EOF

kubectl -n $NS rollout status deployment/shop --timeout=120s
