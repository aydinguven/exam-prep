#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Left-over probe from an interrupted check
kubectl -n default delete pod xa-07-probe --ignore-not-found --now >/dev/null 2>&1

fresh_ns xa-07
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: db
  namespace: xa-07
  labels:
    app: db
spec:
  replicas: 1
  selector:
    matchLabels:
      app: db
  template:
    metadata:
      labels:
        app: db
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      containers:
        - name: nginx
          image: nginx:1.27
          command: ["sh", "-c", "echo db-ok > /usr/share/nginx/html/index.html && exec nginx -g 'daemon off;'"]
          ports:
            - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: db
  namespace: xa-07
spec:
  selector:
    app: db
  ports:
    - port: 80
      targetPort: 80
---
apiVersion: v1
kind: Pod
metadata:
  name: api
  namespace: xa-07
  labels:
    app: api
spec:
  nodeSelector:
    kubernetes.io/hostname: w1
  terminationGracePeriodSeconds: 2
  containers:
    - name: client
      image: busybox:1.36
      command: ["sleep", "86400"]
---
apiVersion: v1
kind: Pod
metadata:
  name: web
  namespace: xa-07
  labels:
    app: web
spec:
  nodeSelector:
    kubernetes.io/hostname: w1
  terminationGracePeriodSeconds: 2
  containers:
    - name: client
      image: busybox:1.36
      command: ["sleep", "86400"]
EOF
kubectl -n xa-07 rollout status deployment/db --timeout=180s
kubectl -n xa-07 wait --for=condition=Ready pod/api pod/web --timeout=180s >/dev/null
