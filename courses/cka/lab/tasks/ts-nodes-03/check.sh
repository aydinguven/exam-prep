#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-nodes-03

check "Node w1 is Ready and schedulable" bash -c '[ "$(kubectl get node w1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}{.spec.unschedulable}")" = "True" ]'
check "No Pod of namespace ts-nodes-03 runs on w1" bash -c "out=\$(kubectl -n $NS get pods --field-selector spec.nodeName=w1 -o name) && [ -z \"\$out\" ]"
check "Deployment web has 3 ready replicas" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.status.readyReplicas}')\" = '3' ]"
check "Deployment cache has 1 ready replica" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy cache -o jsonpath='{.status.readyReplicas}')\" = '1' ]"
