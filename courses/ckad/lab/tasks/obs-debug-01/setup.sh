#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-01

fresh_ns $NS

# busybox httpd knows -p (port), not -P: it prints its usage and exits 1.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: docs-content
data:
  index.html: |
    docs online
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: docs
  labels:
    app: docs
spec:
  replicas: 2
  selector:
    matchLabels:
      app: docs
  template:
    metadata:
      labels:
        app: docs
    spec:
      containers:
      - name: httpd
        image: busybox:1.36
        command: ["httpd"]
        args: ["-f", "-P", "8080", "-h", "/www"]
        ports:
        - containerPort: 8080
        readinessProbe:
          httpGet:
            path: /
            port: 8080
          periodSeconds: 3
        volumeMounts:
        - name: content
          mountPath: /www
      volumes:
      - name: content
        configMap:
          name: docs-content
YAML

# Broken on purpose: wait only until the Pods exist, not until they are ready.
wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pods -l app=docs -o name | wc -l)\" -ge 2 ]" || true
