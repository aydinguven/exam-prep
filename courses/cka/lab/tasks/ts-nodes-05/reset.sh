#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

on_node w1 'B=/root/cka-backup/ts-nodes-05; F=/etc/kubernetes/kubelet.conf;' \
  'if [ -f $B/kubelet.conf ]; then cp -p $B/kubelet.conf $F; rm -rf $B; fi;' \
  'sed -i "/server:/ s/:6433/:6443/" $F;' \
  'systemctl restart kubelet'

echo "Waiting for w1 to become Ready (up to 150s) ..."
wait_for 150 bash -c '[ "$(kubectl get node w1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
