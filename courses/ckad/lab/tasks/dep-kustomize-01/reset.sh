#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Objects of the base that were applied without the overlay are outside the task namespace.
kubectl delete deployments,services,configmaps -A -l app.kubernetes.io/part-of=dep-kustomize-01 --ignore-not-found --wait=false >/dev/null 2>&1 || true
kubectl delete namespace dep-kustomize-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/dep-kustomize-01
