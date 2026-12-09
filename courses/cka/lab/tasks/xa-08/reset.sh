#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The Pod and the claim must be gone before the volume can be removed.
kubectl delete namespace xa-08 --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1
kubectl delete persistentvolume xa-08-pv --ignore-not-found --timeout=60s >/dev/null 2>&1
on_node w1 "rm -rf /opt/cka/xa-08"
