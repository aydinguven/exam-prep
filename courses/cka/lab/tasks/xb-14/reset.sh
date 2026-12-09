#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The claim must be gone before the PV can be deleted.
kubectl delete namespace xb-14 --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1
kubectl delete persistentvolume xb-14-pv --ignore-not-found --wait=false >/dev/null 2>&1
on_node w1 "rm -rf /opt/cka-data/xb-14; rmdir /opt/cka-data 2>/dev/null; true"
rm -rf /opt/cka/xb-14
