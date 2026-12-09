#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Objects that were applied without a namespace are outside the task namespace.
kubectl delete deployments,services -A -l app.kubernetes.io/part-of=dep-kustomize-03 --ignore-not-found --wait=false >/dev/null 2>&1 || true
kubectl -n default get configmaps -o name 2>/dev/null | grep -E '^configmap/report-settings-[a-z0-9]{10}$' | xargs -r kubectl -n default delete --wait=false >/dev/null 2>&1 || true
kubectl delete namespace dep-kustomize-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/dep-kustomize-03
