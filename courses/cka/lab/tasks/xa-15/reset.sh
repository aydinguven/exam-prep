#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xa-15 --ignore-not-found --wait=false >/dev/null
kubectl label nodes --all xa-15/disk- >/dev/null 2>&1
exit 0
