#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-nodes-04

check "Node w1 is schedulable" bash -c 'u=$(kubectl get node w1 -o jsonpath="{.spec.unschedulable}") && [ "$u" != "true" ]'
check "Node w2 has no maintenance taint" bash -c 't=$(kubectl get node w2 -o jsonpath="{.spec.taints[*].key}") && ! grep -qw maintenance <<<"$t"'
check "Node cp1 still has its control-plane taint" bash -c 'kubectl get node cp1 -o jsonpath="{.spec.taints[*].key}" | grep -q "node-role.kubernetes.io/control-plane"'
check "Deployment web has no tolerations" bash -c "t=\$(kubectl -n $NS get deploy web -o jsonpath='{.spec.template.spec.tolerations}') && [ -z \"\$t\" ]"
check "Deployment web has 3 ready replicas" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.status.readyReplicas}')\" = '3' ]"
