#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace f-objects-01 --ignore-not-found --wait=false >/dev/null
