#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-15
RES='.spec.template.spec.containers[?(@.name=="billing")].resources'

check "ResourceQuota billing-quota has the hard limits pods 6, requests.cpu 1, requests.memory 1Gi, limits.cpu 2 and limits.memory 2Gi" bash -c "[ \"\$(kubectl -n $NS get resourcequota billing-quota -o jsonpath='{.spec.hard.pods}/{.spec.hard.requests\.cpu}/{.spec.hard.requests\.memory}/{.spec.hard.limits\.cpu}/{.spec.hard.limits\.memory}')\" = '6/1/1Gi/2/2Gi' ]"
check "Container billing of Deployment billing requests cpu 200m and memory 128Mi" bash -c "[ \"\$(kubectl -n $NS get deployment billing -o jsonpath='{$RES.requests.cpu}/{$RES.requests.memory}')\" = '200m/128Mi' ]"
check "Container billing of Deployment billing is limited to cpu 400m and memory 256Mi" bash -c "[ \"\$(kubectl -n $NS get deployment billing -o jsonpath='{$RES.limits.cpu}/{$RES.limits.memory}')\" = '400m/256Mi' ]"
check "All 3 replicas of Deployment billing are updated and ready, and every Pod requests cpu 200m" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get deployment billing -o jsonpath='{.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '3/3/3/3' ] && [ \"\$(kubectl -n $NS get pods -l app=billing -o jsonpath='{range .items[*]}{.spec.containers[?(@.name==\"billing\")].resources.requests.cpu}{\" \"}{end}' | xargs)\" = '200m 200m 200m' ]"
check "ResourceQuota billing-quota counts 3 Pods, 600m of CPU requests and 768Mi of memory limits" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get resourcequota billing-quota -o jsonpath='{.status.used.pods}/{.status.used.requests\.cpu}/{.status.used.limits\.memory}')\" = '3/600m/768Mi' ]"
