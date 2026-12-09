#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-selfheal-02
K="kubectl -n $NS"

check "DaemonSet node-agent uses image nginx:1.27" bash -c "[ \"\$($K get daemonset node-agent -o jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.27' ]"
check "DaemonSet node-agent has one ready Pod for every node in the cluster" wait_for 30 bash -c "[ \"\$($K get daemonset node-agent -o jsonpath='{.status.numberReady}')\" = \"\$(kubectl get nodes --no-headers | wc -l)\" ]"
check "A node-agent Pod is running on cp1" wait_for 10 bash -c "$K get pods --field-selector spec.nodeName=cp1,status.phase=Running -o name | grep -q node-agent"
check "Node cp1 still has the control-plane NoSchedule taint" bash -c '[ "$(kubectl get node cp1 -o jsonpath="{.spec.taints[?(@.key==\"node-role.kubernetes.io/control-plane\")].effect}")" = "NoSchedule" ]'
