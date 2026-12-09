#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Node w1 is Ready" wait_for 30 bash -c '[ "$(kubectl get node w1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "containerd is active on w1" on_node w1 "systemctl is-active containerd"
check "containerd is enabled at boot on w1" on_node w1 "systemctl is-enabled containerd"
