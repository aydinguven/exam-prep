#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace env-resources-02 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/env-resources-02
