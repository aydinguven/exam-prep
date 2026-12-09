#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace net-pods-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/net-pods-01
