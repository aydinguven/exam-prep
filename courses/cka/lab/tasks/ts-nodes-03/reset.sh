#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl uncordon w1 >/dev/null 2>&1
kubectl uncordon w2 >/dev/null 2>&1
kubectl delete namespace ts-nodes-03 --ignore-not-found --wait=false >/dev/null
