#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-02

fresh_ns $NS

# The ConfigMap has the key SMTP_PORT, the Deployment asks for SMTP-PORT.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: ConfigMap
metadata:
  name: mailer-settings
data:
  SMTP_HOST: smtp.internal.example
  SMTP_PORT: "2525"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mailer
  labels:
    app: mailer
spec:
  replicas: 2
  selector:
    matchLabels:
      app: mailer
  template:
    metadata:
      labels:
        app: mailer
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: mailer
        image: busybox:1.36
        command: ["sh", "-c", "echo relay ${SMTP_HOST}:${SMTP_PORT}; while true; do sleep 3600; done"]
        env:
        - name: SMTP_HOST
          valueFrom:
            configMapKeyRef:
              name: mailer-settings
              key: SMTP_HOST
        - name: SMTP_PORT
          valueFrom:
            configMapKeyRef:
              name: mailer-settings
              key: SMTP-PORT
YAML

# Broken on purpose: wait only until the Pods exist, not until they are ready.
wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pods -l app=mailer -o name | wc -l)\" -ge 2 ]" || true
