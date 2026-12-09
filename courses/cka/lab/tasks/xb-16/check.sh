#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-16
DIR=/opt/cka/xb-16
SVC_IP="$(kubectl -n $NS get service ledger -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
DNS_IP="$(kubectl -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
FORWARD="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' 2>/dev/null | awk '$1=="forward"{print $3; exit}')"

check "File lookup.txt shows ledger.xb-16.svc.cluster.local resolving to the ClusterIP of Service ledger" bash -c "[ -n '$SVC_IP' ] && grep -q 'ledger\.xb-16\.svc\.cluster\.local' $DIR/lookup.txt && grep -qF '$SVC_IP' $DIR/lookup.txt"
check "File dns-ip.txt holds the ClusterIP of the cluster DNS Service" bash -c "[ -n '$DNS_IP' ] && [ \"\$(tr -d '[:space:]' <$DIR/dns-ip.txt)\" = '$DNS_IP' ]"
check "File forward.txt holds the upstream CoreDNS forwards other names to" bash -c "[ -n '$FORWARD' ] && [ \"\$(tr -d '[:space:]' <$DIR/forward.txt)\" = '$FORWARD' ]"
check "The CoreDNS configuration is untouched and CoreDNS is available" bash -c "[ -s $DIR/lookup.txt ] && kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -q 'kubernetes cluster.local' && [ \"\$(kubectl -n kube-system get deployment coredns -o jsonpath='{.status.availableReplicas}')\" -ge 1 ]"
