#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace ts-monitor-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/ts-monitor-01
