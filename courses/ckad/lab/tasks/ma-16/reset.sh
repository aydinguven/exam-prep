#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace ma-16 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/ma-16
