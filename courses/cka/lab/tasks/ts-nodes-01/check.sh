#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Node w2 is Ready" bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "kubelet is active on w2" on_node w2 "systemctl is-active kubelet"
check "kubelet is enabled at boot on w2" on_node w2 "systemctl is-enabled kubelet"
