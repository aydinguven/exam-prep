#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace svc-netpol-04 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/svc-netpol-04
