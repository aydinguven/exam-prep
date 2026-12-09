#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-02
# Short-lived client Pod: exits 0 only if the HTTP request succeeds. Always cleaned up.
PROBE="kubectl -n $NS delete pod check-client --ignore-not-found --wait=true --timeout=30s; timeout 60 kubectl -n $NS run check-client --rm -i --restart=Never --quiet --image=busybox:1.36 -- wget -q -O /dev/null -T 5 http://shop:8080 </dev/null; rc=\$?; kubectl -n $NS delete pod check-client --ignore-not-found --wait=false; exit \$rc"

check "Service shop listens on port 8080 and its EndpointSlices publish port 80 for 2 Pods" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get service shop -o jsonpath='{.spec.ports[*].port}')\" = '8080' ] && [ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=shop -o jsonpath='{.items[*].ports[*].port}')\" = '80' ] && [ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=shop -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
check "A client Pod in the namespace gets an answer from http://shop:8080, served by the unchanged httpd:2.4 Deployment" bash -c "[ \"\$(kubectl -n $NS get deploy shop -o jsonpath='{.spec.template.spec.containers[0].image}/{.spec.template.spec.containers[0].ports[0].containerPort}')\" = 'httpd:2.4/80' ] && { $PROBE; }"
