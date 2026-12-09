#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-strategies-03
D="kubectl -n $NS get deploy ledger -o"

check "Deployment ledger uses the Recreate strategy" bash -c "[ \"\$($D jsonpath='{.spec.strategy.type}')\" = 'Recreate' ]"
check "Container app of Deployment ledger uses image nginx:1.28" bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[?(@.name==\"app\")].image}')\" = 'nginx:1.28' ]"
check "Exactly 3 Pods of ledger exist, all run nginx:1.28, and the Deployment reports 3 updated and ready replicas" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get pods -l app=ledger -o jsonpath='{.items[*].spec.containers[*].image}' | tr ' ' '\n' | sort | uniq -c | xargs)\" = '3 nginx:1.28' ] && [ \"\$($D jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}')\" = '3/3' ]"
check "A running Pod of ledger has SCHEMA_VERSION=2 in container app" bash -c "[ \"\$(kubectl -n $NS exec deploy/ledger -c app -- printenv SCHEMA_VERSION)\" = '2' ]"
