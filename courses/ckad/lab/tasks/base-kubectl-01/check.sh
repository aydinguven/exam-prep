#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=base-kubectl-01

check "Pod cache has a single container with image redis:7" bash -c "[ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.spec.containers[*].image}')\" = 'redis:7' ]"
check "Pod cache has the labels app=cache and tier=backend" bash -c "[ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.metadata.labels.app}/{.metadata.labels.tier}')\" = 'cache/backend' ]"
check "The container declares container port 6379" bash -c "[ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.spec.containers[*].ports[*].containerPort}')\" = '6379' ]"
check "Pod cache is Ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.status.conditions[?(@.type==\"Ready\")].status}')\" = 'True' ]"
check "Inside the container the variable CACHE_MODE has the value volatile" bash -c "[ \"\$(kubectl -n $NS exec cache -- printenv CACHE_MODE)\" = 'volatile' ]"
