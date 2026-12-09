#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Node w2 is Ready" wait_for 30 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "kubelet is active on w2" on_node w2 "systemctl is-active kubelet"
check "systemd on w2 has loaded the current kubelet unit files" on_node w2 '[ "$(systemctl show -p NeedDaemonReload --value kubelet)" = "no" ]'
