#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace svc-netpol-05 svc-netpol-05-partners svc-netpol-05-guests --ignore-not-found --wait=false >/dev/null
