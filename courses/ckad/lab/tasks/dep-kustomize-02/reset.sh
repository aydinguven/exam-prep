#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Objects that were applied without a namespace are outside the task namespace.
kubectl delete deployments,services -A -l app.kubernetes.io/part-of=dep-kustomize-02 --ignore-not-found --wait=false >/dev/null 2>&1 || true
kubectl delete namespace dep-kustomize-02 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/dep-kustomize-02
