#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace ma-10 --ignore-not-found --wait=false >/dev/null
