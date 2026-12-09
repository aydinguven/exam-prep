#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-ingress-02
HOST=shop.example.test
SECRET=shop-tls

fresh_ns "$NS"
kubectl -n "$NS" create deployment shop --image=nginx:1.27 >/dev/null
kubectl -n "$NS" expose deployment shop --name=shop --port=80 >/dev/null

TMP="$(mktemp -d)"
openssl req -x509 -nodes -newkey rsa:2048 -days 30 -subj "/CN=$HOST" \
  -keyout "$TMP/tls.key" -out "$TMP/tls.crt" >/dev/null 2>&1
kubectl -n "$NS" create secret tls "$SECRET" --cert="$TMP/tls.crt" --key="$TMP/tls.key" >/dev/null
rm -rf "$TMP"

kubectl -n "$NS" create ingress shop --class=traefik --rule="$HOST/*=shop:80" >/dev/null
kubectl -n "$NS" rollout status deployment/shop --timeout=120s
