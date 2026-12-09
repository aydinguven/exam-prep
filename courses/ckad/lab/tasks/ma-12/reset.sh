#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace ma-12 --ignore-not-found --wait=false >/dev/null
