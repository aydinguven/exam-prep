#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace env-config-01 --ignore-not-found --wait=false >/dev/null
