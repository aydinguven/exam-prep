#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-strategies-02
PODS="kubectl -n $NS get pods --field-selector=status.phase=Running -o name -l"

check "Deployment checkout-canary has 1 ready replica of image nginx:1.28" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy checkout-canary -o jsonpath='{.spec.template.spec.containers[*].image}/{.spec.replicas}/{.status.readyReplicas}')\" = 'nginx:1.28/1/1' ]"
check "Deployment checkout-stable has 4 ready replicas of image nginx:1.27" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy checkout-stable -o jsonpath='{.spec.template.spec.containers[0].image}/{.spec.replicas}/{.status.readyReplicas}/{.status.replicas}')\" = 'nginx:1.27/4/4/4' ]"
check "1 running Pod has the labels app=checkout and track=canary, 4 have app=checkout and track=stable" wait_for 30 bash -c "[ \"\$($PODS app=checkout,track=canary | wc -l)/\$($PODS app=checkout,track=stable | wc -l)\" = '1/4' ]"
check "Service checkout has exactly 5 endpoints: 4 stable Pods and 1 canary Pod" wait_for 30 bash -c "n=\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=checkout -o jsonpath='{.items[*].endpoints[*].targetRef.name}' | tr ' ' '\n'); [ \"\$(echo \"\$n\" | grep -c '^checkout-stable-')/\$(echo \"\$n\" | grep -c '^checkout-canary-')/\$(echo \"\$n\" | grep -c .)\" = '4/1/5' ]"
