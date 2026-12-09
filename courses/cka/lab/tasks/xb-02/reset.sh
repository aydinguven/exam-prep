#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete clusterrolebinding xb-02-node-reader --ignore-not-found >/dev/null 2>&1
kubectl delete clusterrole xb-02-node-reader --ignore-not-found >/dev/null 2>&1
kubectl delete namespace xb-02 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/xb-02
