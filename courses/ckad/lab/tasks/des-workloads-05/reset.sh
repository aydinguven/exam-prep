#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-workloads-05

# The claims and their dynamically provisioned volumes (reclaim policy Delete) go away with the namespace.
kubectl -n $NS delete statefulset --all --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
kubectl delete namespace $NS --ignore-not-found --wait=false >/dev/null
