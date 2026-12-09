#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-02
# Short-lived client Pod: exits 0 only if the HTTP request succeeds. Always cleaned up.
PROBE="kubectl -n $NS delete pod check-client --ignore-not-found --wait=true --timeout=30s; timeout 60 kubectl -n $NS run check-client --rm -i --restart=Never --quiet --image=busybox:1.36 -- wget -q -O /dev/null -T 5 http://catalog-svc:8080 </dev/null; rc=\$?; kubectl -n $NS delete pod check-client --ignore-not-found --wait=false; exit \$rc"

check "Service catalog-svc is of type ClusterIP" bash -c "[ \"\$(kubectl -n $NS get service catalog-svc -o jsonpath='{.spec.type}')\" = 'ClusterIP' ]"
check "The Service port named http is 8080" bash -c "[ \"\$(kubectl -n $NS get service catalog-svc -o jsonpath='{.spec.ports[?(@.name==\"http\")].port}')\" = '8080' ]"
check "The EndpointSlice of catalog-svc points at port 80 on the 2 catalog Pods" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=catalog-svc -o jsonpath='{.items[*].ports[*].port}')\" = '80' ] && [ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=catalog-svc -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
check "A client Pod in the namespace gets an answer from http://catalog-svc:8080" bash -c "$PROBE"
