#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace f-kubectl-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/f-kubectl-03
