#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

on_node w2 'B=/root/cka-backup/ts-nodes-06;' \
  'if [ -f $B/10-kubeadm.conf ] && [ -f $B/path ]; then cp -p $B/10-kubeadm.conf "$(cat $B/path)"; rm -rf $B; fi;' \
  'systemctl daemon-reload; systemctl restart kubelet; true'

echo "Waiting for w2 to become Ready (up to 150s) ..."
wait_for 150 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
