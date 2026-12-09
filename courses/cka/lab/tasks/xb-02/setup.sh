#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete clusterrolebinding xb-02-node-reader --ignore-not-found >/dev/null 2>&1
kubectl delete clusterrole xb-02-node-reader --ignore-not-found >/dev/null 2>&1
fresh_ns xb-02
kubectl -n xb-02 create serviceaccount auditor >/dev/null

rm -rf /opt/cka/xb-02
mkdir -p /opt/cka/xb-02
chown -R "$LAB_USER": /opt/cka/xb-02
