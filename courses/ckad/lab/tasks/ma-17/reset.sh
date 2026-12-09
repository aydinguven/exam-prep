#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-17

# The claim's dynamically provisioned volume (reclaim policy Delete) goes away with the namespace.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
kubectl delete namespace $NS --ignore-not-found --wait=false >/dev/null
