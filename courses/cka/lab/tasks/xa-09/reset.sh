#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xa-09 --ignore-not-found --wait=false >/dev/null
