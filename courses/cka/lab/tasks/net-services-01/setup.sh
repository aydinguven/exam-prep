#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-services-01

fresh_ns "$NS"
kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n "$NS" rollout status deployment/web --timeout=120s
