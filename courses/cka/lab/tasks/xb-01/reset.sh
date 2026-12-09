#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
B=/root/cka-backup/xb-01

on_node w2 "if [ -f $B/kubelet.conf ]; then cp -p $B/kubelet.conf /etc/kubernetes/kubelet.conf; rm -rf $B; systemctl restart kubelet; fi; systemctl is-active kubelet >/dev/null || systemctl enable --now kubelet"
kubectl uncordon w2 >/dev/null 2>&1
wait_for 120 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
