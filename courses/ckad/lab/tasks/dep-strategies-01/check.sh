#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-strategies-01
SLICES="kubectl -n $NS get endpointslices -l kubernetes.io/service-name=shop -o"

check "Deployment green has 3 ready replicas of image nginx:1.28" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy green -o jsonpath='{.spec.template.spec.containers[*].image}/{.spec.replicas}/{.status.readyReplicas}')\" = 'nginx:1.28/3/3' ]"
check "The Pod template of green has the labels app=shop and version=v2" bash -c "[ \"\$(kubectl -n $NS get deploy green -o jsonpath='{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.version}')\" = 'shop/v2' ]"
check "The selector of Service shop has version=v2" bash -c "[ \"\$(kubectl -n $NS get service shop -o jsonpath='{.spec.selector.version}')\" = 'v2' ]"
check "The EndpointSlices of Service shop list exactly the 3 green Pod IPs" wait_for 20 bash -c "e=\$($SLICES jsonpath='{.items[*].endpoints[*].addresses[*]}' | tr ' ' '\n' | sort | xargs); g=\$(kubectl -n $NS get pods -l app=shop,version=v2 -o jsonpath='{.items[*].status.podIP}' | tr ' ' '\n' | sort | xargs); [ \"\$(echo \$e | wc -w)\" -eq 3 ] && [ \"\$e\" = \"\$g\" ]"
check "Deployment blue still has 3 ready replicas of nginx:1.27 and none of its Pods is an endpoint of Service shop" bash -c "[ \"\$(kubectl -n $NS get deploy blue -o jsonpath='{.spec.template.spec.containers[0].image}/{.status.readyReplicas}')\" = 'nginx:1.27/3' ] && [ \"\$($SLICES jsonpath='{.items[*].endpoints[*].targetRef.name}' | tr ' ' '\n' | grep -c '^blue-')\" = '0' ]"
