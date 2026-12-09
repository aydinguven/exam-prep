#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-06

# A unique value stored in etcd now; the check looks for it inside the snapshot.
TOKEN="xa06-marker-$(date +%s)-$RANDOM$RANDOM"
kubectl -n xa-06 create configmap snapshot-marker --from-literal=token="$TOKEN" >/dev/null

rm -rf /opt/cka/xa-06
mkdir -p /opt/cka/xa-06
chown "$LAB_USER": /opt/cka/xa-06
