#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace xa-17 --ignore-not-found --wait=false >/dev/null
