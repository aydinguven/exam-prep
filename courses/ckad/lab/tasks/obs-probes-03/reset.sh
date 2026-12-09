#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace obs-probes-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/obs-probes-03
