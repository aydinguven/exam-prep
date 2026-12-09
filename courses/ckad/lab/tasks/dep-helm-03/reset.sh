#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for r in mail sms push; do
  helm -n dep-helm-03 uninstall "$r" >/dev/null 2>&1 || true
done
kubectl delete namespace dep-helm-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/dep-helm-03
