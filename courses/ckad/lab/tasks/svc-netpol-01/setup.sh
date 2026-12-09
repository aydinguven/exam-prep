#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-01

fresh_ns $NS

# The backend, and two client Pods that differ only in their role label.
kubectl -n $NS create deployment catalog --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n $NS expose deployment catalog --name=catalog --port=80 >/dev/null
kubectl -n $NS run checkout --image=busybox:1.36 --labels=role=checkout -- sleep 86400 >/dev/null
kubectl -n $NS run crawler --image=busybox:1.36 --labels=role=crawler -- sleep 86400 >/dev/null

kubectl -n $NS rollout status deployment/catalog --timeout=180s
kubectl -n $NS wait --for=condition=Ready pod/checkout pod/crawler --timeout=180s >/dev/null
