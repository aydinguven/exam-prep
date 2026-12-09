#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-02
B=/root/cka-backup/$NS
M=/etc/kubernetes/manifests/kube-controller-manager.yaml
KCM_READY='[ "$(kubectl -n kube-system get pod kube-controller-manager-cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'

# Back up the manifest while the controller manager is healthy (this also refreshes
# an old backup after a cluster upgrade). If it is already broken, start again from
# the existing backup, because deleting the old namespace needs a working one.
mkdir -p "$B"
if [ -f "$M" ] && { [ ! -f "$B/kube-controller-manager.yaml" ] || bash -c "$KCM_READY" >/dev/null 2>&1; }; then
  cp -p "$M" "$B/kube-controller-manager.yaml"
fi
[ -f "$B/kube-controller-manager.yaml" ] || { echo "$M not found" >&2; exit 1; }
cp -p "$B/kube-controller-manager.yaml" "$M"
wait_for 180 bash -c "$KCM_READY" || { echo "kube-controller-manager is not healthy, cannot set up" >&2; exit 1; }

fresh_ns "$NS"
wait_for 30 kubectl -n "$NS" get serviceaccount default

# Point the --kubeconfig flag (only that one) at a file that does not exist.
sed 's#^\( *- --kubeconfig=/etc/kubernetes/\)controller-manager\.conf#\1kube-controller-manager.conf#' "$B/kube-controller-manager.yaml" >"$M"
if ! grep -q -- '- --kubeconfig=/etc/kubernetes/kube-controller-manager.conf' "$M"; then
  cp -p "$B/kube-controller-manager.yaml" "$M"
  echo "could not change the --kubeconfig flag in $M" >&2
  exit 1
fi

echo "Waiting for the controller manager to stop (up to 120s) ..."
wait_for 120 bash -c "! $KCM_READY"

# Created only now, so no controller acts on it.
kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=2 >/dev/null
