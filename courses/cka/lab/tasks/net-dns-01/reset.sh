#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace net-dns-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/net-dns-01
