#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

helm -n dep-helm-01 uninstall front >/dev/null 2>&1 || true
kubectl delete namespace dep-helm-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/dep-helm-01
