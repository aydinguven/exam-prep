#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace obs-debug-04 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/obs-debug-04
