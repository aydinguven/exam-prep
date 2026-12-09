#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-16

fresh_ns $NS
kubectl -n $NS create deployment ledger --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment ledger --port=80 >/dev/null

rm -rf /opt/cka/xb-16
mkdir -p /opt/cka/xb-16
chown -R "$LAB_USER": /opt/cka/xb-16

kubectl -n $NS rollout status deployment/ledger --timeout=120s >/dev/null
