#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-06

fresh_ns $NS

kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: LimitRange
metadata:
  name: fleet-limits
spec:
  limits:
  - type: Container
    min:
      cpu: 50m
      memory: 64Mi
    max:
      cpu: 500m
      memory: 256Mi
YAML

# The memory request (32Mi) is below the LimitRange minimum (64Mi), so every Pod is rejected.
# Nothing to wait for: the Deployment never gets a Pod.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: fleet-telemetry
  labels:
    app: fleet-telemetry
spec:
  replicas: 2
  selector:
    matchLabels:
      app: fleet-telemetry
  template:
    metadata:
      labels:
        app: fleet-telemetry
    spec:
      containers:
      - name: telemetry
        image: nginx:1.27
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: 100m
            memory: 32Mi
          limits:
            cpu: 200m
            memory: 128Mi
YAML
