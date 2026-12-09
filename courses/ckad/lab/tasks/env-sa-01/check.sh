#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-sa-01
TOKEN_DIR=/var/run/secrets/kubernetes.io/serviceaccount

check "ServiceAccount ledger-app exists in namespace env-sa-01" kubectl -n $NS get serviceaccount ledger-app
check "Deployment ledger has 2 ready replicas and all its Pods run under ServiceAccount ledger-app" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy ledger -o jsonpath='{.status.readyReplicas}')/\$(kubectl -n $NS get pods -l app=ledger -o jsonpath='{.items[*].spec.serviceAccountName}')\" = '2/ledger-app ledger-app' ]"
check "Deployment cache has 2 ready replicas and none of its Pods has a ServiceAccount token mount" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy cache -o jsonpath='{.status.readyReplicas}')/\$(kubectl -n $NS get pods -l app=cache -o name | wc -l | tr -d ' ')/\$(kubectl -n $NS get pods -l app=cache -o jsonpath='{.items[*].spec.containers[*].volumeMounts[*].mountPath}' | tr ' ' '\n' | grep -c kubernetes.io/serviceaccount)\" = '2/2/0' ]"
check "Inside a cache Pod the directory /var/run/secrets/kubernetes.io/serviceaccount does not exist" wait_for 10 kubectl -n $NS exec deploy/cache -- test ! -e $TOKEN_DIR
