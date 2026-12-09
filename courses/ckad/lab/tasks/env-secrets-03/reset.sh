#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace env-secrets-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/env-secrets-03
