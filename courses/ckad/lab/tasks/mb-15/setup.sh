#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-15

fresh_ns $NS
kubectl label namespace $NS pod-security.kubernetes.io/enforce=restricted --overwrite >/dev/null

# Rejected by the restricted level: only runAsNonRoot is set. Even once the missing fields are
# added, the busybox image runs as root, so the Pod also needs a numeric runAsUser.
# Nothing to wait for: the Deployment never gets a Pod.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: manifest-sync
  labels:
    app: manifest-sync
spec:
  replicas: 2
  selector:
    matchLabels:
      app: manifest-sync
  template:
    metadata:
      labels:
        app: manifest-sync
    spec:
      terminationGracePeriodSeconds: 1
      securityContext:
        runAsNonRoot: true
      containers:
      - name: sync
        image: busybox:1.36
        command: ["sh", "-c", "while true; do date; sleep 30; done"]
YAML
