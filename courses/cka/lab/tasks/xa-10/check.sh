#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export PATH="$PATH:/usr/local/bin"

check "Helm release web is deployed in namespace xa-10" bash -c 'helm -n xa-10 status web -o json | grep -Eq "\"status\": *\"deployed\""'
check "The release values override replicaCount with 3" bash -c 'helm -n xa-10 get values web -o json | grep -Eq "\"replicaCount\": *\"?3\"?[,}]"'
check "Deployment web-webapp has 3 ready replicas" bash -c '[ "$(kubectl -n xa-10 get deploy web-webapp -o jsonpath="{.spec.replicas}/{.status.readyReplicas}")" = "3/3" ]'
check "Deployment web-webapp runs image nginx:1.28" bash -c '[ "$(kubectl -n xa-10 get deploy web-webapp -o jsonpath="{.spec.template.spec.containers[0].image}")" = "nginx:1.28" ]'
