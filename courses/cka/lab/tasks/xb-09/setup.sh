#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-09

fresh_ns $NS

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
  namespace: xb-09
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
        - name: nginx
          image: nginx:1.27
          ports:
            - name: http
              containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: shop
  namespace: xb-09
  labels:
    app: shop
spec:
  selector:
    app: shop
  ports:
    - name: web
      port: 80
      targetPort: web
EOF

kubectl -n $NS rollout status deployment/shop --timeout=120s >/dev/null
