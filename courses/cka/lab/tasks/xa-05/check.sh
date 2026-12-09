#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Node w2 is Ready" wait_for 20 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "kubelet on w2 is active and stays up" on_node w2 'p=$(systemctl show kubelet -p MainPID --value); [ -n "$p" ] && [ "$p" != "0" ] && sleep 12 && [ "$(systemctl show kubelet -p MainPID --value)" = "$p" ] && systemctl is-active kubelet'
check "Deployment node-check has 1 ready replica on w2" wait_for 30 bash -c '[ "$(kubectl -n xa-05 get deploy node-check -o jsonpath="{.status.readyReplicas}")" = "1" ] && [ "$(kubectl -n xa-05 get pods -l app=node-check --field-selector=status.phase=Running -o jsonpath="{.items[*].spec.nodeName}")" = "w2" ]'
