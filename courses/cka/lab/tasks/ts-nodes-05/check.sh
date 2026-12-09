#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Node w1 is Ready" wait_for 30 bash -c '[ "$(kubectl get node w1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "kubelet is active on w1" on_node w1 "systemctl is-active kubelet"
check "The kubelet kubeconfig on w1 points at API server port 6443" on_node w1 "grep -Eq 'server: https://.+:6443' /etc/kubernetes/kubelet.conf"
