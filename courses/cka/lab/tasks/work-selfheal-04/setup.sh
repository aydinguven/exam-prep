#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-selfheal-04

# Clean up a previous run first: Pods, then the namespace with its claims.
kubectl -n $NS delete statefulset --all --ignore-not-found >/dev/null 2>&1 || true
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS
