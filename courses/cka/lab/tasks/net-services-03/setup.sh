#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-services-03

fresh_ns "$NS"
kubectl -n "$NS" create deployment peers --image=nginx:1.27 --replicas=3 >/dev/null
kubectl -n "$NS" create deployment front --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n "$NS" expose deployment front --name=front --port=80 >/dev/null
kubectl -n "$NS" rollout status deployment/peers --timeout=120s
kubectl -n "$NS" rollout status deployment/front --timeout=120s
