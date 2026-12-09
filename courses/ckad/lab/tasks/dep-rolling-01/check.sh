#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-rolling-01

check "Deployment web uses the RollingUpdate strategy with maxUnavailable 0" bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.spec.strategy.type}/{.spec.strategy.rollingUpdate.maxUnavailable}' | tr -d '%')\" = 'RollingUpdate/0' ]"
check "Deployment web has maxSurge 2" bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.spec.strategy.rollingUpdate.maxSurge}')\" = '2' ]"
check "Deployment web runs image nginx:1.28" bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.28' ]"
check "All 4 replicas are updated and ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '4/4/4' ]"
check "The Deployment carries the change-cause \"nginx 1.28\"" bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.metadata.annotations.kubernetes\.io/change-cause}')\" = 'nginx 1.28' ]"
