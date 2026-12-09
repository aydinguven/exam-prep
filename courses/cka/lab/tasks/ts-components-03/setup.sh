#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
B=/root/cka-backup/ts-components-03
M=/etc/kubernetes/manifests/kube-apiserver.yaml
AWAY=/etc/kubernetes/kube-apiserver.yaml

# Back up the manifest while the API server is healthy (this also refreshes an old
# backup after a cluster upgrade). If it is already down, as on a second run, keep
# the existing backup. This probe is the only kubectl call: nothing after the
# break may need the API.
mkdir -p "$B"
if [ -f "$M" ] && { [ ! -f "$B/kube-apiserver.yaml" ] || kubectl get --raw /readyz --request-timeout=5s >/dev/null 2>&1; }; then
  cp -p "$M" "$B/kube-apiserver.yaml"
fi
[ -f "$B/kube-apiserver.yaml" ] || { echo "$M not found" >&2; exit 1; }

# "Move" the manifest one directory up, out of the kubelet's sight.
cp -p "$B/kube-apiserver.yaml" "$AWAY"
rm -f "$M"

echo "Waiting for the API server to stop (up to 120s) ..."
wait_for 120 bash -c '! ss -ltn | grep -q ":6443 "'
