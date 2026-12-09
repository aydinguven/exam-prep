#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xb-07 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/xb-07 /root/cka-backup/xb-07
