#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xb-10 --ignore-not-found --wait=false >/dev/null
kubectl label node w1 xb-10-disk- >/dev/null 2>&1
exit 0
