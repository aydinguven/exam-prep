#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-03

fresh_ns $NS

# A CPU request of 25 whole cores: no node in the lab can ever hold such a Pod.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: renderer
  labels:
    app: renderer
spec:
  replicas: 3
  selector:
    matchLabels:
      app: renderer
  template:
    metadata:
      labels:
        app: renderer
    spec:
      containers:
      - name: render
        image: nginx:1.27
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: "25"
            memory: 64Mi
YAML

# Broken on purpose: wait only until the Pods exist, not until they are ready.
wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pods -l app=renderer -o name | wc -l)\" -ge 3 ]" || true
