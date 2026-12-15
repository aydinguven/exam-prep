#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-scheduling-04
D="kubectl -n $NS get deployment edge -o"

check "Deployment edge uses image nginx:1.27 and has 2 ready replicas" wait_for 60 bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[0].image}/{.status.readyReplicas}')\" = 'nginx:1.27/2' ]"
check "The Pod template has a required node affinity on the label work-scheduling-04-zone with the operator In" bash -c '[ "$(kubectl -n work-scheduling-04 get deployment edge -o jsonpath="{.spec.template.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[*].matchExpressions[?(@.key==\"work-scheduling-04-zone\")].operator}")" = "In" ]'
check "The affinity allows exactly the values east and west" bash -c '[ "$(kubectl -n work-scheduling-04 get deployment edge -o jsonpath="{.spec.template.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[*].matchExpressions[?(@.key==\"work-scheduling-04-zone\")].values[*]}" | tr " " "\n" | sort | xargs)" = "east west" ]'
check "All Pods of the namespace run on w1" bash -c "[ \"\$(kubectl -n $NS get pods -o jsonpath='{.items[*].spec.nodeName}' | tr ' ' '\n' | sort -u)\" = 'w1' ]"
check "The zone labels of w1 and w2 are unchanged" bash -c "[ \"\$(kubectl get node w1 -o jsonpath='{.metadata.labels.work-scheduling-04-zone}')/\$(kubectl get node w2 -o jsonpath='{.metadata.labels.work-scheduling-04-zone}')\" = 'east/north' ]"
