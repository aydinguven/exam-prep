#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for r in north south; do
  helm -n mb-13 uninstall "$r" >/dev/null 2>&1 || true
done
kubectl delete namespace mb-13 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/mb-13
