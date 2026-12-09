#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-netpol-03

fresh_ns "$NS"
kubectl -n "$NS" create deployment api --image=nginx:1.27 >/dev/null
kubectl -n "$NS" create deployment reports --image=nginx:1.27 >/dev/null
kubectl -n "$NS" expose deployment api --name=api --port=80 >/dev/null
kubectl -n "$NS" expose deployment reports --name=reports --port=80 >/dev/null
kubectl -n "$NS" run client --image=busybox:1.36 --labels=app=client -- sleep 86400 >/dev/null

kubectl -n "$NS" rollout status deployment/api --timeout=120s
kubectl -n "$NS" rollout status deployment/reports --timeout=120s
kubectl -n "$NS" wait --for=condition=Ready pod/client --timeout=120s >/dev/null
