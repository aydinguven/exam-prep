#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace arch-rbac-05 --ignore-not-found --wait=false >/dev/null
