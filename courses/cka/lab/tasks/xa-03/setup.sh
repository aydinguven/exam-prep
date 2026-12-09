#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-03
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: xa-03
  labels:
    app: web
spec:
  replicas: 2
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
EOF
kubectl -n xa-03 rollout status deployment/web --timeout=180s
