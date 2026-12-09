#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace dep-strategies-02 --ignore-not-found --wait=false >/dev/null
