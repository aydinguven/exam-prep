#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
B=/root/cka-backup/ts-components-04
M=/etc/kubernetes/manifests/kube-apiserver.yaml

if [ -f "$B/kube-apiserver.yaml" ]; then
  cp -p "$B/kube-apiserver.yaml" "$M"
  rm -rf "$B"
fi

echo "Waiting for the API server (up to 240s) ..."
wait_for 240 kubectl get --raw /readyz
wait_for 120 bash -c '[ "$(kubectl get node cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
