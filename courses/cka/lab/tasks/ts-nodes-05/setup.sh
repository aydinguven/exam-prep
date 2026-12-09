#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Back up once (or start again from the backup), then change the API server port.
on_node w1 'B=/root/cka-backup/ts-nodes-05; F=/etc/kubernetes/kubelet.conf; mkdir -p $B;' \
  'if [ -f $B/kubelet.conf ]; then cp -p $B/kubelet.conf $F; else cp -p $F $B/kubelet.conf; fi;' \
  'sed -i "/server:/ s/:6443/:6433/" $F;' \
  'grep -q ":6433" $F || { echo "could not change the server line in $F" >&2; exit 1; };' \
  'systemctl restart kubelet' || exit 1

echo "Waiting for w1 to go NotReady (up to 150s) ..."
wait_for 150 bash -c '[ "$(kubectl get node w1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" != "True" ]'
