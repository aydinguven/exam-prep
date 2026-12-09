#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-security-03

fresh_ns $NS

# Broken on purpose: runAsNonRoot is set, but busybox:1.36 starts as root (UID 0) and no
# runAsUser is given, so the kubelet refuses to start the container (CreateContainerConfigError).
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: quote-api
  labels:
    app: quote-api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: quote-api
  template:
    metadata:
      labels:
        app: quote-api
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: api
        image: busybox:1.36
        command: ["httpd", "-f", "-p", "8080"]
        ports:
        - containerPort: 8080
        securityContext:
          runAsNonRoot: true
          allowPrivilegeEscalation: false
YAML

# Do not wait for readiness: the Pods cannot start. Give the error a moment to show up.
wait_for 60 bash -c "kubectl -n $NS get pods -l app=quote-api | grep -q CreateContainerConfigError" || true
