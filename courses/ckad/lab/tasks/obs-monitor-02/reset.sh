#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace obs-monitor-02 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/obs-monitor-02
