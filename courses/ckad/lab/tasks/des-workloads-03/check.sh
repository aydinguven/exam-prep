#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-workloads-03
DS="kubectl -n $NS get daemonset log-tailer -o"
AGENT='.spec.template.spec.containers[?(@.name=="agent")]'
# The nodes without the control plane role: w1 and w2 in the lab.
WORKERS="kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o"

check "DaemonSet log-tailer runs container agent with image nginx:1.27" bash -c "[ \"\$($DS jsonpath='{$AGENT.image}')\" = 'nginx:1.27' ]"
check "Its Pod template has the label app=log-tailer" bash -c "[ \"\$($DS jsonpath='{.spec.template.metadata.labels.app}')\" = 'log-tailer' ]"
check "Container agent requests 50m CPU and 32Mi memory" bash -c "[ \"\$($DS jsonpath='{$AGENT.resources.requests.cpu} {$AGENT.resources.requests.memory}')\" = '50m 32Mi' ]"
check "The DaemonSet has one ready Pod for every worker node" wait_for 90 bash -c "w=\$($WORKERS name | grep -c .); [ \"\$($DS jsonpath='{.status.desiredNumberScheduled}/{.status.numberReady}')\" = \"\$w/\$w\" ]"
check "Its Pods run on the worker nodes only, none on cp1" wait_for 30 bash -c "w=\$($WORKERS custom-columns=NAME:.metadata.name --no-headers | sort | xargs); [ -n \"\$w\" ] && [ \"\$(kubectl -n $NS get pods -l app=log-tailer -o custom-columns=NODE:.spec.nodeName --no-headers | sort | xargs)\" = \"\$w\" ]"
