#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace work-scheduling-04 --ignore-not-found --wait=false >/dev/null
kubectl label nodes --all work-scheduling-04-zone- >/dev/null 2>&1 || true
