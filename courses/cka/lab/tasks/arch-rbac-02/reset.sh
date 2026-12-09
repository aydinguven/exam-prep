#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete clusterrolebinding arch-rbac-02-node-viewer-binding --ignore-not-found >/dev/null
kubectl delete clusterrole arch-rbac-02-node-viewer --ignore-not-found >/dev/null
kubectl delete namespace arch-rbac-02 --ignore-not-found --wait=false >/dev/null
