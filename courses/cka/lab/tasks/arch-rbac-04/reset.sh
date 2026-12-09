#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete certificatesigningrequest arch-rbac-04-jane --ignore-not-found >/dev/null
kubectl delete namespace arch-rbac-04 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/arch-rbac-04
