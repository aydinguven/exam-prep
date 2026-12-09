#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete clusterrolebinding arch-rbac-02-node-viewer-binding --ignore-not-found >/dev/null
kubectl delete clusterrole arch-rbac-02-node-viewer --ignore-not-found >/dev/null
fresh_ns arch-rbac-02
kubectl -n arch-rbac-02 create serviceaccount monitor >/dev/null
