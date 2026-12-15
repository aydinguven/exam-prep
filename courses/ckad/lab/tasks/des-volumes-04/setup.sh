#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-04
PV=des-volumes-04-pv

# Clean up a previous run first: Pods, then the namespace (and its claim), then the volume.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS
kubectl delete pv $PV --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
