#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
B=/root/cka-backup/ts-components-04
M=/etc/kubernetes/manifests/kube-apiserver.yaml

# Back up the manifest while the API server is healthy (this also refreshes an old
# backup after a cluster upgrade). If it is already down, as on a second run, keep
# the existing backup. This probe is the only kubectl call: nothing after the
# break may need the API.
mkdir -p "$B"
if [ -f "$M" ] && { [ ! -f "$B/kube-apiserver.yaml" ] || kubectl get --raw /readyz --request-timeout=5s >/dev/null 2>&1; }; then
  cp -p "$M" "$B/kube-apiserver.yaml"
fi
[ -f "$B/kube-apiserver.yaml" ] || { echo "$M not found" >&2; exit 1; }

# Point the API server at a port where no etcd listens.
sed 's#\(--etcd-servers=https://127\.0\.0\.1\):2379#\1:2389#' "$B/kube-apiserver.yaml" >"$M"
if ! grep -q -- '--etcd-servers=https://127.0.0.1:2389' "$M"; then
  cp -p "$B/kube-apiserver.yaml" "$M"
  echo "could not change --etcd-servers in $M" >&2
  exit 1
fi

echo "Waiting for the API server to stop (up to 120s) ..."
wait_for 120 bash -c '! ss -ltn | grep -q ":6443 "'
