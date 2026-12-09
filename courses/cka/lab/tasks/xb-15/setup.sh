#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The static Pod manifest must go first, or the kubelet keeps recreating the mirror Pod.
on_node w1 "rm -f /etc/kubernetes/manifests/xb-15-*.yaml /etc/kubernetes/manifests/xb-15-*.yml; mkdir -p /etc/kubernetes/manifests"
wait_for 60 bash -c '! kubectl -n xb-15 get pod web-w1'
fresh_ns xb-15
kubectl delete priorityclass xb-15-critical --ignore-not-found >/dev/null 2>&1
