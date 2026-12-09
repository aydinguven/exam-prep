#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-sc-02

# Remove Pods of a previous run first so its claim can be released and deleted.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
fresh_ns $NS
wait_for 20 kubectl get storageclass local-path
