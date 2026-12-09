#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

helm -n arch-helm-kustomize-01 uninstall web >/dev/null 2>&1
kubectl delete namespace arch-helm-kustomize-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/arch-helm-kustomize-01
