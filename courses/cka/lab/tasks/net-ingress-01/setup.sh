#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-ingress-01

fresh_ns "$NS"
kubectl -n "$NS" create deployment shop --image=nginx:1.27 >/dev/null
kubectl -n "$NS" create deployment blog --image=httpd:2.4 >/dev/null
kubectl -n "$NS" expose deployment shop --name=shop --port=80 >/dev/null
kubectl -n "$NS" expose deployment blog --name=blog --port=8080 --target-port=80 >/dev/null
kubectl -n "$NS" rollout status deployment/shop --timeout=120s
kubectl -n "$NS" rollout status deployment/blog --timeout=120s
