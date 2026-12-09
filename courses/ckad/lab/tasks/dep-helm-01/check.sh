#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-helm-01
VALUES=/opt/ckad/dep-helm-01/storefront/values.yaml

check "Release front is deployed in namespace dep-helm-01" bash -c "[ \"\$(helm -n $NS list --deployed -q --filter '^front\$')\" = 'front' ]"
check "The release carries the values replicaCount 2 and image.tag 1.28, and the chart's values.yaml still has its defaults" bash -c "grep -q '^replicaCount: 1\$' $VALUES && grep -q '^  tag: \"1.27\"\$' $VALUES && [ \"\$(helm -n $NS get values front -o json | jq -r '\"\(.replicaCount)/\(.image.tag)\"')\" = '2/1.28' ]"
check "Deployment front-storefront runs image nginx:1.28" bash -c "[ \"\$(kubectl -n $NS get deployment front-storefront -o jsonpath='{.spec.template.spec.containers[?(@.name==\"web\")].image}')\" = 'nginx:1.28' ]"
check "Deployment front-storefront has 2 replicas and both are ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deployment front-storefront -o jsonpath='{.spec.replicas}/{.status.readyReplicas}')\" = '2/2' ]"
check "Service front-storefront has 2 ready endpoints" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=front-storefront -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
