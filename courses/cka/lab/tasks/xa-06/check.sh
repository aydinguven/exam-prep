#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export SNAP=/opt/cka/xa-06/etcd-snapshot.db

check "Snapshot file /opt/cka/xa-06/etcd-snapshot.db exists and is not empty" test -s "$SNAP"
check "etcdutl accepts the file as a valid snapshot" bash -c 'test -s "$SNAP" && PATH=$PATH:/usr/local/bin etcdutl snapshot status "$SNAP"'
check "The snapshot was taken from this cluster after the exam setup" bash -c 'T=$(kubectl -n xa-06 get configmap snapshot-marker -o jsonpath="{.data.token}"); [ -n "$T" ] && grep -a -q "$T" "$SNAP"'
check "/opt/cka/xa-06/status.txt holds the snapshot status table" bash -c 'grep -q "TOTAL KEYS" /opt/cka/xa-06/status.txt && grep -Eq "^\| *[0-9a-f]+ *\| *[0-9]+ *\|" /opt/cka/xa-06/status.txt'
