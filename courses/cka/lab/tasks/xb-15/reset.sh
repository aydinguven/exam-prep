#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Remove the static Pod manifest first, then wait for the kubelet to remove the mirror Pod.
on_node w1 "rm -f /etc/kubernetes/manifests/xb-15-*.yaml /etc/kubernetes/manifests/xb-15-*.yml"
wait_for 60 bash -c '! kubectl -n xb-15 get pod web-w1'
kubectl delete namespace xb-15 --ignore-not-found --wait=false >/dev/null
kubectl delete priorityclass xb-15-critical --ignore-not-found >/dev/null 2>&1
exit 0
