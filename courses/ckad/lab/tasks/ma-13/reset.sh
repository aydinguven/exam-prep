#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export PATH="$PATH:/usr/local/bin"

helm -n ma-13 uninstall newsletter >/dev/null 2>&1 || true
kubectl delete namespace ma-13 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/ma-13
