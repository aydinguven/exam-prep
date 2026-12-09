#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-multi-02

fresh_ns $NS

# The app writes its log to a file in an emptyDir. Nothing sends it to stdout yet.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ticker
  labels:
    app: ticker
spec:
  replicas: 1
  selector:
    matchLabels:
      app: ticker
  template:
    metadata:
      labels:
        app: ticker
    spec:
      terminationGracePeriodSeconds: 5
      volumes:
      - name: logs
        emptyDir: {}
      containers:
      - name: app
        image: busybox:1.36
        command:
        - sh
        - -c
        - 'i=0; while true; do i=$((i+1)); echo "ticker: order $i processed" >> /var/log/app/app.log; sleep 2; done'
        volumeMounts:
        - name: logs
          mountPath: /var/log/app
YAML

kubectl -n $NS rollout status deployment/ticker --timeout=180s
