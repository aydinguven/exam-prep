#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xb-12 --ignore-not-found --wait=false >/dev/null
