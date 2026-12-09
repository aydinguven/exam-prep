#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-deploy-02
D="kubectl -n $NS get deployment api -o"

check "Deployment api uses the RollingUpdate strategy" bash -c "[ \"\$($D jsonpath='{.spec.strategy.type}')\" = 'RollingUpdate' ]"
check "maxSurge is 1" bash -c "[ \"\$($D jsonpath='{.spec.strategy.rollingUpdate.maxSurge}')\" = '1' ]"
check "maxUnavailable is 0" bash -c "[ \"\$($D jsonpath='{.spec.strategy.rollingUpdate.maxUnavailable}')\" = '0' ]"
check "Deployment api is not paused" bash -c "$D name && [ \"\$($D jsonpath='{.spec.paused}')\" != 'true' ]"
check "Pod template uses image nginx:1.28" bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.28' ]"
check "All 4 replicas are updated and ready" wait_for 30 bash -c "[ \"\$($D jsonpath='{.status.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}')\" = '4/4/4' ]"
