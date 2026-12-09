#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-scheduling-01
D="kubectl -n $NS get deployment cache -o"
T=".spec.template.spec"

check "Node w2 has the label disktype=ssd" bash -c "[ \"\$(kubectl get node w2 -o jsonpath='{.metadata.labels.disktype}')\" = 'ssd' ]"
check "No other node has the label disktype=ssd" bash -c "[ \"\$(kubectl get nodes -l disktype=ssd -o jsonpath='{.items[*].metadata.name}')\" = 'w2' ]"
check "Deployment cache uses image redis:7 and has 2 ready replicas" wait_for 30 bash -c "[ \"\$($D jsonpath='{$T.containers[0].image}/{.status.readyReplicas}')\" = 'redis:7/2' ]"
check "Pod template selects nodes by the label disktype" bash -c "[ \"\$($D jsonpath='{$T.nodeSelector.disktype}')\" = 'ssd' ] || $D jsonpath='{$T.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[*].matchExpressions[*].key}' | grep -qw disktype"
check "All Pods of the namespace run on w2" bash -c "[ \"\$(kubectl -n $NS get pods -o jsonpath='{.items[*].spec.nodeName}' | tr ' ' '\n' | sort -u)\" = 'w2' ]"
