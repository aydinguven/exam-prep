#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xb-03 --ignore-not-found --wait=false >/dev/null
