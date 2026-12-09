#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace ts-network-02 --ignore-not-found --wait=false >/dev/null
