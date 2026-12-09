#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-autoscale-01

fresh_ns $NS
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: work-autoscale-01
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
      containers:
      - name: nginx
        image: nginx:1.27
        resources:
          requests:
            cpu: 100m
          limits:
            cpu: 200m
EOF
kubectl -n $NS rollout status deployment/web --timeout=120s
