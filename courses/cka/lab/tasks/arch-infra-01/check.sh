#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "No swap is active on w2" on_node w2 '[ "$(wc -l < /proc/swaps)" -le 1 ]'
check "/etc/fstab on w2 has no active swap entry" on_node w2 '! grep -Eq "^[[:space:]]*[^#[:space:]][^#]*[[:space:]]swap[[:space:]]" /etc/fstab'
check "net.ipv4.ip_forward is 1 on w2" on_node w2 '[ "$(sysctl -n net.ipv4.ip_forward)" = "1" ]'
check "/etc/sysctl.d/k8s.conf on w2 sets net.ipv4.ip_forward = 1" on_node w2 'grep -Eq "^[[:space:]]*net\.ipv4\.ip_forward[[:space:]]*=[[:space:]]*1[[:space:]]*$" /etc/sysctl.d/k8s.conf'
check "kubelet is active on w2 and the node is Ready" bash -c 'on_node w2 "systemctl is-active kubelet" && [ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
