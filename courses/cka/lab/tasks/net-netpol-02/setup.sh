#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-netpol-02

fresh_ns "$NS"
fresh_ns "$NS-trusted"
fresh_ns "$NS-guest"
kubectl label namespace "$NS-trusted" zone=trusted --overwrite >/dev/null

kubectl -n "$NS" apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
      - name: admin
        image: busybox:1.36
        command: ["sh", "-c", "echo admin > /tmp/index.html && exec httpd -f -p 8080 -h /tmp"]
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: api
spec:
  selector:
    app: api
  ports:
  - name: http
    port: 80
    targetPort: 80
  - name: admin
    port: 8080
    targetPort: 8080
YAML

for n in "$NS" "$NS-trusted" "$NS-guest"; do
  kubectl -n "$n" run tester --image=busybox:1.36 --labels=app=tester -- sleep 86400 >/dev/null
done

kubectl -n "$NS" rollout status deployment/api --timeout=120s
for n in "$NS" "$NS-trusted" "$NS-guest"; do
  kubectl -n "$n" wait --for=condition=Ready pod/tester --timeout=120s >/dev/null
done
