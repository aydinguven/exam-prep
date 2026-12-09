#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace work-scheduling-01 --ignore-not-found --wait=false >/dev/null
kubectl label nodes --all disktype- >/dev/null 2>&1 || true
