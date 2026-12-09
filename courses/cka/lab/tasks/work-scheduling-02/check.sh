#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-scheduling-02

check "Node w1 has the taint dedicated=batch:NoSchedule" bash -c '[ "$(kubectl get node w1 -o jsonpath="{.spec.taints[?(@.key==\"dedicated\")].value}:{.spec.taints[?(@.key==\"dedicated\")].effect}")" = "batch:NoSchedule" ]'
check "Pod batch-worker has a toleration for the key dedicated" bash -c '[ "$(kubectl -n work-scheduling-02 get pod batch-worker -o jsonpath="{.spec.tolerations[?(@.key==\"dedicated\")].key}")" = "dedicated" ]'
check "Pod batch-worker is Running on node w1" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pod batch-worker -o jsonpath='{.status.phase}/{.spec.nodeName}')\" = 'Running/w1' ]"
