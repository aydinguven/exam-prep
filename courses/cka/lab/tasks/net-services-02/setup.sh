#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-services-02

fresh_ns "$NS"
kubectl -n "$NS" create deployment api --image=httpd:2.4 --replicas=2 >/dev/null
kubectl -n "$NS" rollout status deployment/api --timeout=120s
