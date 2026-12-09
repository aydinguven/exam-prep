#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xa-10 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/xa-10
