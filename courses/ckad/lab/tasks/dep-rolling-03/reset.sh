#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace dep-rolling-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/dep-rolling-03
