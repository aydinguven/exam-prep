#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-11

fresh_ns $NS

# The loop ends with "don" where the shell needs "done": a syntax error, the container exits.
# minReadySeconds keeps a container that runs for a moment from counting as available.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mailer
  labels:
    app: mailer
spec:
  replicas: 2
  minReadySeconds: 5
  selector:
    matchLabels:
      app: mailer
  template:
    metadata:
      labels:
        app: mailer
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: mailer
        image: busybox:1.36
        command: ["sh", "-c"]
        args: ["echo mailer ready; while true; do date; sleep 30; don"]
YAML

# Broken on purpose: wait only until both Pods have crashed once, so the symptom is visible.
wait_for 90 bash -c '[ "$(kubectl -n ma-11 get pods -l app=mailer -o jsonpath="{.items[*].status.containerStatuses[*].restartCount}" | tr " " "\n" | grep -c "^[1-9]")" -ge 2 ]' || true
