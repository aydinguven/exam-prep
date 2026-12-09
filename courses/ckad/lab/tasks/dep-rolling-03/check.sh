#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-rolling-03
DIR=/opt/ckad/dep-rolling-03
D="kubectl -n $NS get deploy billing -o"

check "/opt/ckad/dep-rolling-03/revision.txt holds the number the wanted revision had before the rollback" bash -c "[ \"\$(tr -d '[:space:]' <$DIR/revision.txt)\" = '1' ]"
check "Container app of Deployment billing uses image nginx:1.27" bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[?(@.name==\"app\")].image}')\" = 'nginx:1.27' ]"
check "Container app has LOG_LEVEL set to warn" bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[?(@.name==\"app\")].env[?(@.name==\"LOG_LEVEL\")].value}')\" = 'warn' ]"
check "All 3 replicas run the rolled-back template and are ready" wait_for 60 bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[?(@.name==\"app\")].image}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = 'nginx:1.27/3/3/3' ]"
