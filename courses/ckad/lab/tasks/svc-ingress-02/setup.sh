#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-ingress-02
HOST=portal.example.com

fresh_ns $NS
kubectl -n $NS create deployment api --image=nginx:1.27 >/dev/null
kubectl -n $NS create deployment status --image=httpd:2.4 >/dev/null
kubectl -n $NS expose deployment api --name=api --port=8080 --target-port=80 >/dev/null
kubectl -n $NS expose deployment status --name=status --port=9090 --target-port=80 >/dev/null

# Self-signed certificate for the host, stored as a TLS Secret.
TMP="$(mktemp -d)"
openssl req -x509 -nodes -newkey rsa:2048 -days 30 -subj "/CN=$HOST" \
  -addext "subjectAltName=DNS:$HOST" \
  -keyout "$TMP/tls.key" -out "$TMP/tls.crt" >/dev/null 2>&1
kubectl -n $NS create secret tls portal-tls --cert="$TMP/tls.crt" --key="$TMP/tls.key" >/dev/null
rm -rf "$TMP"

kubectl -n $NS rollout status deployment/api --timeout=180s
kubectl -n $NS rollout status deployment/status --timeout=180s
