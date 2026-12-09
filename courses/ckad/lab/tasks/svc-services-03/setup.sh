#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-03

fresh_ns $NS
kubectl -n $NS create deployment storefront --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n $NS rollout status deployment/storefront --timeout=180s
