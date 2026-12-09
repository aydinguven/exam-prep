#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace net-netpol-02 net-netpol-02-trusted net-netpol-02-guest --ignore-not-found --wait=false >/dev/null
