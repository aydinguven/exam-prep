#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-02
B=/root/cka-backup/$NS
M=/etc/kubernetes/manifests/kube-controller-manager.yaml

if [ -f "$B/kube-controller-manager.yaml" ]; then
  cp -p "$B/kube-controller-manager.yaml" "$M"
  rm -rf "$B"
fi

echo "Waiting for the controller manager (up to 180s) ..."
wait_for 180 bash -c '[ "$(kubectl -n kube-system get pod kube-controller-manager-cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null
