#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The API server answers" wait_for 30 kubectl get --raw /readyz
check "Pod kube-apiserver-cp1 is Ready" wait_for 30 bash -c '[ "$(kubectl -n kube-system get pod kube-apiserver-cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
check "kube-apiserver is configured with etcd at https://127.0.0.1:2379" grep -q -- "--etcd-servers=https://127.0.0.1:2379" /etc/kubernetes/manifests/kube-apiserver.yaml
