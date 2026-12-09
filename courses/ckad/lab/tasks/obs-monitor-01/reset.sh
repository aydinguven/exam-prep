#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace obs-monitor-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/obs-monitor-01
