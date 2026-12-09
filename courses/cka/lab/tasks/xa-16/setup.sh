#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-16
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: store
  namespace: xa-16
  labels:
    app: store
spec:
  replicas: 1
  selector:
    matchLabels:
      app: store
  template:
    metadata:
      labels:
        app: store
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      containers:
        - name: nginx
          image: nginx:1.27
          command: ["sh", "-c", "mkdir -p /usr/share/nginx/html/shop && echo store-ok > /usr/share/nginx/html/shop/index.html && echo store-ok > /usr/share/nginx/html/index.html && exec nginx -g 'daemon off;'"]
          ports:
            - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: store
  namespace: xa-16
spec:
  selector:
    app: store
  ports:
    - port: 80
      targetPort: 80
EOF
kubectl -n xa-16 rollout status deployment/store --timeout=180s
