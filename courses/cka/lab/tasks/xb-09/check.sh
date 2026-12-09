#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-09
RUN="timeout 60 kubectl -n $NS run --rm -i --restart=Never --image=busybox:1.36"
DEL="kubectl -n $NS delete pod --ignore-not-found --timeout=20s"

check "Service shop answers on port 80 from inside the cluster" bash -c "$DEL xb09-probe-a; $RUN xb09-probe-a -- wget -qO- -T 3 http://shop </dev/null; rc=\$?; $DEL xb09-probe-a; exit \$rc"
check "The EndpointSlice of Service shop lists two endpoints on port 80" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=shop -o jsonpath='{.items[*].ports[*].port}')\" = '80' ] && [ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=shop -o jsonpath='{.items[*].endpoints[*].addresses[0]}' | wc -w)\" -eq 2 ]"
check "Service shop still selects app=shop on port 80 and Deployment shop still runs 2 replicas of nginx:1.27 with ready endpoints" bash -c "[ \"\$(kubectl -n $NS get service shop -o jsonpath='{.spec.selector.app} {.spec.ports[0].port}')\" = 'shop 80' ] && [ \"\$(kubectl -n $NS get deployment shop -o jsonpath='{.spec.template.spec.containers[0].image} {.spec.template.spec.containers[0].ports[0].containerPort} {.status.readyReplicas}')\" = 'nginx:1.27 80 2' ] && kubectl -n $NS get endpointslices -l kubernetes.io/service-name=shop -o jsonpath='{.items[*].ports[*].port}' | grep -q 80"
