#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-06

# Remove a manifest from an earlier attempt first; otherwise the kubelet would
# recreate the mirror Pod in the fresh namespace.
on_node w1 "mkdir -p /etc/kubernetes/manifests; rm -f /etc/kubernetes/manifests/guard.yaml" || exit 1
wait_for 90 bash -c "! kubectl -n $NS get pod guard-w1"

fresh_ns "$NS"
