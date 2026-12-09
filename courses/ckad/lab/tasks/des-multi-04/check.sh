#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-multi-04
TPL=.spec.template.spec

check "Init container wait-for-inventory still uses busybox:1.36 and its command now waits for the host inventory" bash -c "kubectl -n $NS get deploy storefront -o jsonpath='{$TPL.initContainers[?(@.name==\"wait-for-inventory\")].command} {$TPL.initContainers[?(@.name==\"wait-for-inventory\")].args}' | grep -Eq '(^|[^a-z-])inventory([^a-z-]|\$)' && [ \"\$(kubectl -n $NS get deploy storefront -o jsonpath='{$TPL.initContainers[?(@.name==\"wait-for-inventory\")].image}')\" = 'busybox:1.36' ]"
check "Both replicas of Deployment storefront are updated and ready" wait_for 120 bash -c "[ \"\$(kubectl -n $NS get deploy storefront -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '2/2/2' ]"
check "The init container ran to completion in both storefront Pods" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pods -l app=storefront -o jsonpath='{.items[*].status.initContainerStatuses[?(@.name==\"wait-for-inventory\")].state.terminated.reason}' | tr ' ' '\n' | grep -c Completed)\" = '2' ]"
