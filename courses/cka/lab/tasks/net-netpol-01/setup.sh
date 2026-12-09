#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-netpol-01

fresh_ns "$NS"
kubectl -n "$NS" create deployment web --image=nginx:1.27 >/dev/null
kubectl -n "$NS" create deployment api --image=nginx:1.27 >/dev/null
kubectl -n "$NS" expose deployment web --name=web --port=80 >/dev/null
kubectl -n "$NS" expose deployment api --name=api --port=80 >/dev/null
kubectl -n "$NS" run frontend --image=busybox:1.36 --labels=app=frontend -- sleep 86400 >/dev/null
kubectl -n "$NS" run batch --image=busybox:1.36 --labels=app=batch -- sleep 86400 >/dev/null

kubectl -n "$NS" rollout status deployment/web --timeout=120s
kubectl -n "$NS" rollout status deployment/api --timeout=120s
kubectl -n "$NS" wait --for=condition=Ready pod/frontend pod/batch --timeout=120s >/dev/null
