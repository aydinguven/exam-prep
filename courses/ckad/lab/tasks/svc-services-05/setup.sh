#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-05
DB=svc-services-05-db

fresh_ns $NS
fresh_ns $DB

# The backend and its Service, in their own namespace.
kubectl -n $DB apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: store
  labels:
    app: store
spec:
  replicas: 2
  selector:
    matchLabels:
      app: store
  template:
    metadata:
      labels:
        app: store
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: store
  labels:
    app: store
spec:
  selector:
    app: store
  ports:
  - port: 8080
    targetPort: 80
    protocol: TCP
YAML

# The client calls the backend by a short name, which only resolves inside its own namespace.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  labels:
    app: frontend
spec:
  replicas: 1
  selector:
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: app
        image: busybox:1.36
        env:
        - name: BACKEND_URL
          value: http://store:8080
        command:
        - sh
        - -c
        - |
          while true; do
            if wget -q -O /dev/null -T 3 "$BACKEND_URL"; then
              echo "backend ok"
            else
              echo "backend unreachable: $BACKEND_URL"
            fi
            sleep 5
          done
YAML

kubectl -n $DB rollout status deployment/store --timeout=180s
kubectl -n $NS rollout status deployment/frontend --timeout=180s
