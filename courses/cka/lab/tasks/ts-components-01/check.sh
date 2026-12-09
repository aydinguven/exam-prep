#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-01

check "Pod kube-scheduler-cp1 is Ready" wait_for 30 bash -c '[ "$(kubectl -n kube-system get pod kube-scheduler-cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "Deployment web has 2 ready replicas" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.status.readyReplicas}')\" = '2' ]"
