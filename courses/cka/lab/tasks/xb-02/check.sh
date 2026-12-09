#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-02
SA=system:serviceaccount:xb-02:auditor
CANI="kubectl auth can-i --as=$SA"

check "ServiceAccount auditor can list nodes and watch persistentvolumes in the whole cluster" bash -c "$CANI list nodes && $CANI watch persistentvolumes && $CANI get nodes"
check "ClusterRole xb-02-node-reader grants only get, list and watch" bash -c "[ \"\$(kubectl get clusterrole xb-02-node-reader -o jsonpath='{.rules[*].verbs[*]}' | tr ' ' '\n' | sort -u | tr '\n' ' ')\" = 'get list watch ' ]"
check "ClusterRoleBinding xb-02-node-reader binds that ClusterRole to the ServiceAccount" bash -c "[ \"\$(kubectl get clusterrolebinding xb-02-node-reader -o jsonpath='{.roleRef.kind}/{.roleRef.name} {.subjects[0].kind}/{.subjects[0].namespace}/{.subjects[0].name}')\" = 'ClusterRole/xb-02-node-reader ServiceAccount/xb-02/auditor' ]"
check "The ServiceAccount can create and delete deployments in namespace xb-02" bash -c "$CANI create deployments.apps -n $NS && $CANI delete deployments.apps -n $NS"
check "The ServiceAccount can create deployments in xb-02 but not in namespace default" bash -c "$CANI create deployments.apps -n $NS && ! $CANI create deployments.apps -n default"
check "File can-delete-nodes.txt holds the answer no" bash -c "[ \"\$(tr -d '[:space:]' </opt/cka/xb-02/can-delete-nodes.txt)\" = 'no' ]"
