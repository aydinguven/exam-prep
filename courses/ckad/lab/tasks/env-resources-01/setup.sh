#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-resources-01

fresh_ns $NS

# Container api has no resources; container log-agent already has requests equal to its
# limits. One container without resources is enough to make the Pods Burstable.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: invoice-api
  labels:
    app: invoice-api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: invoice-api
  template:
    metadata:
      labels:
        app: invoice-api
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: api
        image: nginx:1.27
        ports:
        - containerPort: 80
      - name: log-agent
        image: busybox:1.36
        command: ["sh", "-c", "while true; do sleep 3600; done"]
        resources:
          requests:
            cpu: 50m
            memory: 32Mi
          limits:
            cpu: 50m
            memory: 32Mi
YAML

kubectl -n $NS rollout status deployment/invoice-api --timeout=180s
