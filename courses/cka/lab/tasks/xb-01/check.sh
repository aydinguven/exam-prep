#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
B=/root/cka-backup/xb-01

check "Node w2 is Ready" wait_for 30 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "Node w2 accepts new Pods: not cordoned, no not-ready or unreachable taint" wait_for 30 bash -c 'o="$(kubectl get node w2 -o jsonpath="{.spec.unschedulable} {.spec.taints[*].key}")" || exit 1; ! printf "%s" "$o" | grep -Eq "true|not-ready|unreachable"'
check "The kubelet on w2 points at the correct API server address" on_node w2 "[ -f $B/kubelet.conf ] && [ \"\$(grep server: /etc/kubernetes/kubelet.conf)\" = \"\$(grep server: $B/kubelet.conf)\" ]"
