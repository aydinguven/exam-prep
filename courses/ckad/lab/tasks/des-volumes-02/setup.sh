#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-02

# Pods first, so that a claim left over from a previous run is released quickly.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS
