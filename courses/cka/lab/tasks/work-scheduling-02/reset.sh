#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace work-scheduling-02 --ignore-not-found --wait=false >/dev/null
for n in cp1 w1 w2; do
  kubectl taint node "$n" dedicated- >/dev/null 2>&1 || true
done
