#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace mb-05 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/mb-05
