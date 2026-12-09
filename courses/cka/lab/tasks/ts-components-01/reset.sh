#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-01
B=/root/cka-backup/$NS
M=/etc/kubernetes/manifests/kube-scheduler.yaml

if [ -f "$B/kube-scheduler.yaml" ]; then
  cp -p "$B/kube-scheduler.yaml" "$M"
  rm -rf "$B"
fi

echo "Waiting for the scheduler (up to 180s) ..."
wait_for 180 bash -c '[ "$(kubectl -n kube-system get pod kube-scheduler-cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null
