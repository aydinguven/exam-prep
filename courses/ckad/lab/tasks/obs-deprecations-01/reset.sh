#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace obs-deprecations-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/obs-deprecations-01
