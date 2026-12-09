#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace arch-lifecycle-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/arch-lifecycle-01
