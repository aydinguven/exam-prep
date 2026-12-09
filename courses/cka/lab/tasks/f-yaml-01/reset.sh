#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace f-yaml-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/f-yaml-01
