#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace base-yaml-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/base-yaml-01
