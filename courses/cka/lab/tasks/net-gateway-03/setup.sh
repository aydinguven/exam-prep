#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-gateway-03
HOST=store.example.test
SECRET=store-tls

fresh_ns "$NS"
kubectl -n "$NS" create deployment front --image=nginx:1.27 >/dev/null
kubectl -n "$NS" create deployment api --image=httpd:2.4 >/dev/null
kubectl -n "$NS" expose deployment front --name=front --port=80 >/dev/null
kubectl -n "$NS" expose deployment api --name=api --port=8080 --target-port=80 >/dev/null

TMP="$(mktemp -d)"
openssl req -x509 -nodes -newkey rsa:2048 -days 30 -subj "/CN=$HOST" \
  -keyout "$TMP/tls.key" -out "$TMP/tls.crt" >/dev/null 2>&1
kubectl -n "$NS" create secret tls "$SECRET" --cert="$TMP/tls.crt" --key="$TMP/tls.key" >/dev/null
rm -rf "$TMP"

kubectl -n "$NS" apply -f - >/dev/null <<'YAML'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: store
spec:
  ingressClassName: traefik
  tls:
  - hosts:
    - store.example.test
    secretName: store-tls
  rules:
  - host: store.example.test
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: api
            port:
              number: 8080
      - path: /
        pathType: Prefix
        backend:
          service:
            name: front
            port:
              number: 80
YAML

kubectl -n "$NS" rollout status deployment/front --timeout=120s
kubectl -n "$NS" rollout status deployment/api --timeout=120s
