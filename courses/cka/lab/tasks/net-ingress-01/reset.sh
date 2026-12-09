#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace net-ingress-01 --ignore-not-found --wait=false >/dev/null
