#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl -n default delete pod xa-07-probe --ignore-not-found --now >/dev/null 2>&1
kubectl delete namespace xa-07 --ignore-not-found --wait=false >/dev/null
