#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-04
# Short-lived client Pod: exits 0 only if the HTTP request succeeds. Always cleaned up.
PROBE="kubectl -n $NS delete pod check-client --ignore-not-found --wait=true --timeout=30s; timeout 60 kubectl -n $NS run check-client --rm -i --restart=Never --quiet --image=busybox:1.36 -- wget -q -O /dev/null -T 5 http://inventory </dev/null; rc=\$?; kubectl -n $NS delete pod check-client --ignore-not-found --wait=false; exit \$rc"

check "Service inventory has 2 endpoints" wait_for 20 bash -c '[ "$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=inventory -o jsonpath="{.items[*].endpoints[*].addresses[*]}" | wc -w)" -eq 2 ]'
check "The endpoints are the Pods of Deployment inventory, which still carry app=inventory and tier=backend" wait_for 20 bash -c '[ "$(kubectl -n "$NS" get deploy inventory -o jsonpath="{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.tier}")" = "inventory/backend" ] && [ "$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=inventory -o jsonpath="{.items[*].endpoints[*].addresses[*]}" | tr " " "\n" | sort | tr "\n" " ")" = "$(kubectl -n "$NS" get pods -l app=inventory,tier=backend -o jsonpath="{.items[*].status.podIP}" | tr " " "\n" | sort | tr "\n" " ")" ]'
check "A client Pod in the namespace gets an answer from http://inventory" bash -c "$PROBE"
