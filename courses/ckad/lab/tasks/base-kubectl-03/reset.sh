#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace base-kubectl-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/base-kubectl-03
