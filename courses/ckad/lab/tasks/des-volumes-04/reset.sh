#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-04

# Order matters: Pods first, then the claim (with the namespace), then the volume. The empty directory on the node stays: CKAD tasks do not touch nodes.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
kubectl delete namespace $NS --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1 || true
kubectl delete pv des-volumes-04-pv --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
