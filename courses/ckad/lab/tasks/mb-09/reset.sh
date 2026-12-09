#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace mb-09 --ignore-not-found --wait=false >/dev/null
