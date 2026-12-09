#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-17
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: worker
  namespace: xa-17
  labels:
    app: worker
spec:
  replicas: 1
  selector:
    matchLabels:
      app: worker
  template:
    metadata:
      labels:
        app: worker
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      containers:
        - name: nginx
          image: nginx:1.27
          ports:
            - containerPort: 80
          resources:
            requests:
              cpu: 100m
              memory: 32Mi
EOF
kubectl -n xa-17 rollout status deployment/worker --timeout=180s
