#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace work-autoscale-01 --ignore-not-found --wait=false >/dev/null
