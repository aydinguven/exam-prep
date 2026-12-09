#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-01
# Short-lived client Pod: exits 0 only if the HTTP request succeeds. Always cleaned up.
PROBE="kubectl -n $NS delete pod check-client --ignore-not-found --wait=true --timeout=30s; timeout 60 kubectl -n $NS run check-client --rm -i --restart=Never --quiet --image=busybox:1.36 -- wget -q -O /dev/null -T 5 http://api </dev/null; rc=\$?; kubectl -n $NS delete pod check-client --ignore-not-found --wait=false; exit \$rc"

check "The EndpointSlices of Service api list the 2 Pods of Deployment api, whose labels are unchanged" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=api -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ] && [ \"\$(kubectl -n $NS get pods -l app=api,tier=backend --field-selector=status.phase=Running --no-headers | wc -l)\" -eq 2 ]"
check "A client Pod in the namespace gets an answer from http://api" bash -c "$PROBE"
