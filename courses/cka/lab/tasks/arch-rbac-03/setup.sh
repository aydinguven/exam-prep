#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-rbac-03

fresh_ns "$NS"
kubectl -n "$NS" create serviceaccount reporter >/dev/null
kubectl -n "$NS" create role pod-reader --verb=get,list,watch --resource=pods >/dev/null
# The break: the binding points at a Role name that does not exist.
kubectl -n "$NS" create rolebinding reporter-binding --role=pod-viewer --serviceaccount="$NS:reporter" >/dev/null
kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n "$NS" rollout status deployment/web --timeout=120s
