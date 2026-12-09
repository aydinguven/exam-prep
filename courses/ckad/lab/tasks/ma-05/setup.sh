#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-05

fresh_ns $NS

# nginx serves the file "ready", so GET /ready answers 200.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: reviews
  labels:
    app: reviews
spec:
  replicas: 2
  selector:
    matchLabels:
      app: reviews
  template:
    metadata:
      labels:
        app: reviews
    spec:
      containers:
      - name: web
        image: nginx:1.27
        command: ["sh", "-c", "echo ready > /usr/share/nginx/html/ready && exec nginx -g 'daemon off;'"]
        ports:
        - containerPort: 80
YAML

kubectl -n $NS rollout status deployment/reviews --timeout=180s
