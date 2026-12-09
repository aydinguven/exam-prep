#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-dns-01
OUT=/opt/cka/net-dns-01

fresh_ns "$NS"
kubectl -n "$NS" create deployment backend --image=nginx:1.27 >/dev/null
kubectl -n "$NS" expose deployment backend --name=backend --port=80 >/dev/null
kubectl -n "$NS" rollout status deployment/backend --timeout=120s

mkdir -p "$OUT"
rm -f "$OUT/fqdn.txt" "$OUT/ip.txt" "$OUT/dns-server.txt" "$OUT/lookup.txt"
chown -R "$LAB_USER" "$OUT"
