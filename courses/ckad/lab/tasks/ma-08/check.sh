#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-08

check "Deployment storefront-canary runs image nginx:1.28" bash -c '[ "$(kubectl -n "$NS" get deploy storefront-canary -o jsonpath="{.spec.template.spec.containers[*].image}")" = "nginx:1.28" ]'
check "storefront-canary selects and labels its Pods with app=storefront and track=canary" bash -c '[ "$(kubectl -n "$NS" get deploy storefront-canary -o jsonpath="{.spec.selector.matchLabels.app}/{.spec.selector.matchLabels.track}/{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.track}")" = "storefront/canary/storefront/canary" ]'
check "Deployment storefront-canary has 1 ready replica" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get deploy storefront-canary -o jsonpath="{.spec.replicas}/{.status.readyReplicas}")" = "1/1" ]'
check "Deployment storefront-stable has 4 ready replicas of nginx:1.27" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get deploy storefront-stable -o jsonpath="{.spec.replicas}/{.status.readyReplicas}/{.spec.template.spec.containers[0].image}")" = "4/4/nginx:1.27" ]'
check "Service storefront has 5 endpoints, 4 stable Pods and 1 canary Pod" wait_for 30 bash -c 'n="$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=storefront -o jsonpath="{.items[*].endpoints[*].targetRef.name}" | tr " " "\n")"; [ "$(echo "$n" | grep -c "^storefront-stable-")/$(echo "$n" | grep -c "^storefront-canary-")" = "4/1" ]'
