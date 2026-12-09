#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-rolling-04
DIR=/opt/ckad/dep-rolling-04

# This directory holds one file for check.sh only. The user never writes here, so it stays root's.
rm -rf "$DIR"
install -d -m 755 "$DIR"

fresh_ns $NS

# Revision 1
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: notifier
  labels:
    app: notifier
spec:
  replicas: 3
  selector:
    matchLabels:
      app: notifier
  template:
    metadata:
      labels:
        app: notifier
    spec:
      containers:
      - name: app
        image: nginx:1.27
        env:
        - name: QUEUE
          value: mail
        ports:
        - containerPort: 80
YAML
kubectl -n $NS rollout status deployment/notifier --timeout=180s

# Revision 2, so that the history is not empty when the user arrives.
kubectl -n $NS set env deployment/notifier QUEUE=mail-priority >/dev/null
kubectl -n $NS rollout status deployment/notifier --timeout=180s

# The revision the user starts from. check.sh expects exactly one more.
kubectl -n $NS get deployment notifier -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}' >"$DIR/.start-revision"
chmod 644 "$DIR/.start-revision"
