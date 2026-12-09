#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Deployment reporter has 2 ready replicas" bash -c '[ "$(kubectl -n xa-02 get deploy reporter -o jsonpath="{.spec.replicas}/{.status.readyReplicas}")" = "2/2" ]'
check "Ready Pods run image busybox:1.36 and print reporter starting" bash -c '[ "$(kubectl -n xa-02 get deploy reporter -o jsonpath="{.spec.template.spec.containers[0].image}/{.status.readyReplicas}")" = "busybox:1.36/2" ] && kubectl -n xa-02 logs deploy/reporter | grep -q "reporter starting"'
check "The container process is sleep 3600" bash -c 'kubectl -n xa-02 exec deploy/reporter -- ps | grep -q "sleep 3600"'
