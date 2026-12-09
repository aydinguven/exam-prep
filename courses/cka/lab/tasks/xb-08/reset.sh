#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xb-08 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/xb-08
