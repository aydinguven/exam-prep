#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl uncordon w1 >/dev/null 2>&1
kubectl taint node w2 maintenance- >/dev/null 2>&1
kubectl delete namespace ts-nodes-04 --ignore-not-found --wait=false >/dev/null
