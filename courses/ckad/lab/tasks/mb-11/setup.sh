#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-11

fresh_ns $NS

# nginx listens on port 80, but the readiness probe asks port 8080, so no Pod ever becomes Ready.
# Nothing to wait for: the rollout never completes.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: courier-portal
  labels:
    app: courier-portal
spec:
  replicas: 2
  selector:
    matchLabels:
      app: courier-portal
  template:
    metadata:
      labels:
        app: courier-portal
    spec:
      containers:
      - name: portal
        image: nginx:1.27
        ports:
        - containerPort: 80
        readinessProbe:
          httpGet:
            path: /
            port: 8080
          periodSeconds: 5
          failureThreshold: 3
YAML
