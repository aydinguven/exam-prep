#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-15

check "PriorityClass xb-15-critical has value 1000000, preemption policy Never and is not the global default" bash -c "[ \"\$(kubectl get priorityclass xb-15-critical -o jsonpath='{.value} {.preemptionPolicy}')\" = '1000000 Never' ] && [ \"\$(kubectl get priorityclass xb-15-critical -o jsonpath='{.globalDefault}')\" != 'true' ]"
check "Pod web-w1 is Running on w1 in namespace xb-15 with image nginx:1.27" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod web-w1 -o jsonpath='{.status.phase} {.spec.nodeName} {.spec.containers[0].image}')\" = 'Running w1 nginx:1.27' ]"
check "The Pod is a static Pod defined in /etc/kubernetes/manifests/xb-15-web.yaml on w1" bash -c "[ \"\$(kubectl -n $NS get pod web-w1 -o jsonpath='{.metadata.annotations.kubernetes\.io/config\.source} {.metadata.ownerReferences[0].kind}')\" = 'file Node' ] && on_node w1 'test -f /etc/kubernetes/manifests/xb-15-web.yaml'"
check "The Pod uses PriorityClass xb-15-critical and got priority 1000000" bash -c "[ \"\$(kubectl -n $NS get pod web-w1 -o jsonpath='{.spec.priorityClassName} {.spec.priority}')\" = 'xb-15-critical 1000000' ]"
