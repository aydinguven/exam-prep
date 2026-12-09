#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Deployment cache has 3 ready replicas" bash -c '[ "$(kubectl -n xa-15 get deploy cache -o jsonpath="{.spec.replicas}/{.status.readyReplicas}")" = "3/3" ]'
check "The Pod template has the nodeSelector xa-15/disk=ssd" bash -c 'kubectl -n xa-15 get deploy cache -o jsonpath="{.spec.template.spec.nodeSelector}" | grep -q "\"xa-15/disk\":\"ssd\""'
check "Node labels are untouched and all cache Pods run on w1" bash -c '[ "$(kubectl get nodes -l xa-15/disk -o name)" = "node/w1" ] && [ "$(kubectl get nodes -l xa-15/disk=ssd -o name)" = "node/w1" ] && [ "$(kubectl -n xa-15 get pods -l app=cache --field-selector=status.phase=Running -o jsonpath="{.items[*].spec.nodeName}")" = "w1 w1 w1" ]'
