#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-03

fresh_ns $NS
kubectl -n $NS create deployment api --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment api --port=80 >/dev/null
kubectl -n $NS create deployment other --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment other --port=80 >/dev/null
kubectl -n $NS create deployment client --image=busybox:1.36 -- sleep 3600 >/dev/null

for d in api other client; do
  kubectl -n $NS rollout status deployment/$d --timeout=120s >/dev/null
done
