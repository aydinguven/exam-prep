#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-lifecycle-02

check "The API server answers" wait_for 90 kubectl get --raw /readyz
check "The running etcd container mounts /var/lib/etcd-restore" bash -c 'ID="$(crictl ps --name etcd -q 2>/dev/null | head -1)" && [ -n "$ID" ] && crictl inspect "$ID" 2>/dev/null | grep -Eq "\"hostPath\": *\"/var/lib/etcd-restore\""'
check "/var/lib/etcd-restore holds an etcd member directory" test -d /var/lib/etcd-restore/member
check "ConfigMap release-notes has version=stable again" bash -c '[ "$(kubectl -n "$NS" get configmap release-notes -o jsonpath="{.data.version}")" = "stable" ]'
check "ConfigMap mistake no longer exists" bash -c 'kubectl get namespace "$NS" && ! kubectl -n "$NS" get configmap mistake'
