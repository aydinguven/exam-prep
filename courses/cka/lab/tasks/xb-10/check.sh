#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-10

check "Node w1 has the label xb-10-disk=ssd" bash -c "kubectl get nodes -l xb-10-disk=ssd -o name | grep -qx 'node/w1'"
check "Deployment orders requires nodes labelled xb-10-disk=ssd through required node affinity" bash -c "kubectl -n $NS get deployment orders -o jsonpath='{range .spec.template.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[*].matchExpressions[*]}{.key}={.operator}={.values[*]}{\"\\n\"}{end}' | grep -qx 'xb-10-disk=In=ssd'"
check "log-tail is an init container with restartPolicy Always and image busybox:1.36" bash -c '[ "$(kubectl -n xb-10 get deployment orders -o jsonpath="{.spec.template.spec.initContainers[?(@.name==\"log-tail\")].restartPolicy} {.spec.template.spec.initContainers[?(@.name==\"log-tail\")].image}")" = "Always busybox:1.36" ]'
check "Two orders Pods are ready on w1, each with a running log-tail sidecar" wait_for 90 bash -c '[ "$(kubectl -n xb-10 get deployment orders -o jsonpath="{.status.readyReplicas} {.status.updatedReplicas} {.status.replicas}")" = "2 2 2" ] && [ "$(kubectl -n xb-10 get pods -l app=orders -o jsonpath="{.items[*].spec.nodeName}")" = "w1 w1" ] && [ "$(kubectl -n xb-10 get pods -l app=orders -o jsonpath="{.items[*].status.initContainerStatuses[?(@.name==\"log-tail\")].state.running.startedAt}" | wc -w)" -eq 2 ]'
check "The sidecar prints the application log" wait_for 20 bash -c "kubectl -n $NS logs deploy/orders -c log-tail --tail=20 | grep -q 'order processed'"
