#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-12
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: xa-12
  labels:
    app: api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      containers:
        - name: nginx
          image: nginx:1.27
          command: ["sh", "-c", "mkdir -p /usr/share/nginx/html/api && echo api-ok > /usr/share/nginx/html/api/index.html && echo api-ok > /usr/share/nginx/html/index.html && exec nginx -g 'daemon off;'"]
          ports:
            - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: api
  namespace: xa-12
spec:
  selector:
    app: api
  ports:
    - port: 8080
      targetPort: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: xa-12
  labels:
    app: web
spec:
  replicas: 1
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      containers:
        - name: nginx
          image: nginx:1.27
          command: ["sh", "-c", "echo web-ok > /usr/share/nginx/html/index.html && exec nginx -g 'daemon off;'"]
          ports:
            - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: xa-12
spec:
  selector:
    app: web
  ports:
    - port: 80
      targetPort: 80
EOF
kubectl -n xa-12 rollout status deployment/api --timeout=180s
kubectl -n xa-12 rollout status deployment/web --timeout=180s
