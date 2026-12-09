#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-09
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: orders
  namespace: xa-09
  labels:
    app: orders
spec:
  replicas: 2
  selector:
    matchLabels:
      app: orders
  template:
    metadata:
      labels:
        app: orders
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      containers:
        - name: nginx
          image: nginx:1.27
          command: ["sh", "-c", "echo orders-ok > /usr/share/nginx/html/index.html && exec nginx -g 'daemon off;'"]
          ports:
            - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: orders
  namespace: xa-09
  labels:
    app: orders
spec:
  type: ClusterIP
  selector:
    app: order
  ports:
    - name: http
      port: 80
      targetPort: 80
EOF
kubectl -n xa-09 rollout status deployment/orders --timeout=180s
