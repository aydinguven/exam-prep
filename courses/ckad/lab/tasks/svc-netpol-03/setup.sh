#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-03

fresh_ns $NS

# queue: the database the worker needs. metrics: a Service the worker must not reach.
kubectl -n $NS create deployment queue --image=redis:7 >/dev/null
kubectl -n $NS expose deployment queue --name=queue --port=6379 >/dev/null
kubectl -n $NS create deployment metrics --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment metrics --name=metrics --port=80 >/dev/null
kubectl -n $NS create deployment worker --image=busybox:1.36 --replicas=2 -- sleep 86400 >/dev/null

kubectl -n $NS rollout status deployment/queue --timeout=180s
kubectl -n $NS rollout status deployment/metrics --timeout=180s
kubectl -n $NS rollout status deployment/worker --timeout=180s
