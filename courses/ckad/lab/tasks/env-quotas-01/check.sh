#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-quotas-01
C=".spec.limits[?(@.type==\\\"Container\\\")]"
R=".spec.containers[*].resources"

check "ResourceQuota team-budget has the hard limits pods 5, requests.cpu 1, requests.memory 1Gi, limits.cpu 2 and limits.memory 2Gi" bash -c "[ \"\$(kubectl -n $NS get resourcequota team-budget -o jsonpath='{.spec.hard.pods}/{.spec.hard.requests\.cpu}/{.spec.hard.requests\.memory}/{.spec.hard.limits\.cpu}/{.spec.hard.limits\.memory}')\" = '5/1/1Gi/2/2Gi' ]"
check "LimitRange container-defaults gives containers a default request of cpu 100m and memory 64Mi" bash -c "[ \"\$(kubectl -n $NS get limitrange container-defaults -o jsonpath=\"{$C.defaultRequest.cpu}/{$C.defaultRequest.memory}\")\" = '100m/64Mi' ]"
check "LimitRange container-defaults gives containers a default limit of cpu 200m and memory 128Mi" bash -c "[ \"\$(kubectl -n $NS get limitrange container-defaults -o jsonpath=\"{$C.default.cpu}/{$C.default.memory}\")\" = '200m/128Mi' ]"
check "Pod probe runs image nginx:1.27 and is Running" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod probe -o jsonpath='{.spec.containers[*].image}/{.status.phase}')\" = 'nginx:1.27/Running' ]"
check "The container of Pod probe got requests cpu 100m, memory 64Mi and limits cpu 200m, memory 128Mi" bash -c "[ \"\$(kubectl -n $NS get pod probe -o jsonpath='{$R.requests.cpu}/{$R.requests.memory}/{$R.limits.cpu}/{$R.limits.memory}')\" = '100m/64Mi/200m/128Mi' ]"
check "ResourceQuota team-budget counts 1 Pod with 100m of CPU requests" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get resourcequota team-budget -o jsonpath='{.status.used.pods}/{.status.used.requests\.cpu}')\" = '1/100m' ]"
