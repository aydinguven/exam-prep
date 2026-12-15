#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-gateway-04

fresh_ns "$NS"
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gw
  namespace: net-gateway-04
spec:
  gatewayClassName: traefik
  listeners:
  - name: http
    protocol: HTTP
    port: 80
EOF
kubectl -n "$NS" get gateways.gateway.networking.k8s.io web-gw >/dev/null
