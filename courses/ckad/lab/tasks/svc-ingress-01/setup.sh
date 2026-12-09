#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-ingress-01

fresh_ns $NS
kubectl -n $NS create deployment shop-web --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment shop-web --name=shop-web --port=8080 --target-port=80 >/dev/null
kubectl -n $NS rollout status deployment/shop-web --timeout=180s
