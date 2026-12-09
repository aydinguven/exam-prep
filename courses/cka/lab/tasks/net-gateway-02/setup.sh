#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-gateway-02

fresh_ns "$NS"
kubectl -n "$NS" create deployment app-v1 --image=nginx:1.27 >/dev/null
kubectl -n "$NS" create deployment app-v2 --image=nginx:1.28 >/dev/null
kubectl -n "$NS" expose deployment app-v1 --name=app-v1 --port=80 >/dev/null
kubectl -n "$NS" expose deployment app-v2 --name=app-v2 --port=80 >/dev/null

kubectl -n "$NS" apply -f - >/dev/null <<'YAML'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: app-gw
spec:
  gatewayClassName: traefik
  listeners:
  - name: http
    protocol: HTTP
    port: 80
YAML

kubectl -n "$NS" rollout status deployment/app-v1 --timeout=120s
kubectl -n "$NS" rollout status deployment/app-v2 --timeout=120s
