#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace ts-logs-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/ts-logs-03
