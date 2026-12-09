#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-sc-02

# Pods first, then the namespace with its claim. The class has reclaim policy Delete,
# so the provisioner removes the PersistentVolume and its directory by itself.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
kubectl delete namespace $NS --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1 || true
