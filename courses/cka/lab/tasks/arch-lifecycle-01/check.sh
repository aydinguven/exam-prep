#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export F=/opt/cka/arch-lifecycle-01/etcd-snapshot.db
export TOKEN="$(kubectl -n arch-lifecycle-01 get configmap marker -o jsonpath='{.data.token}')"

check "/opt/cka/arch-lifecycle-01/etcd-snapshot.db exists and is not empty" test -s "$F"
check "etcdutl snapshot status accepts the file as a valid snapshot" etcdutl snapshot status "$F"
check "The snapshot was taken after the task was set up" bash -c '[ -n "$TOKEN" ] && grep -aq "$TOKEN" "$F"'
