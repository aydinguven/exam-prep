#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-06

check "Pod ledger is Running with image busybox:1.36 in container ledger" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get pod ledger -o jsonpath="{.status.phase}/{.spec.containers[?(@.name==\"ledger\")].image}")" = "Running/busybox:1.36" ]'
check "The container process runs as UID 2000 and GID 3000" bash -c '[ "$(kubectl -n "$NS" exec ledger -c ledger -- sh -c "id -u; id -g" | tr "\n" "/")" = "2000/3000/" ]'
check "allowPrivilegeEscalation is false on container ledger" bash -c '[ "$(kubectl -n "$NS" get pod ledger -o jsonpath="{.spec.containers[?(@.name==\"ledger\")].securityContext.allowPrivilegeEscalation}")" = "false" ]'
check "All capabilities are dropped and only NET_BIND_SERVICE is added" bash -c '[ "$(kubectl -n "$NS" get pod ledger -o jsonpath="{.spec.containers[?(@.name==\"ledger\")].securityContext.capabilities.drop[*]}/{.spec.containers[?(@.name==\"ledger\")].securityContext.capabilities.add[*]}")" = "ALL/NET_BIND_SERVICE" ]'
check "The root filesystem of container ledger is read-only" bash -c '[ "$(kubectl -n "$NS" get pod ledger -o jsonpath="{.spec.containers[?(@.name==\"ledger\")].securityContext.readOnlyRootFilesystem}")" = "true" ]'
check "Volume scratch is an emptyDir mounted at /scratch and the process can write there" bash -c 'kubectl -n "$NS" get pod ledger -o jsonpath="{.spec.volumes[?(@.name==\"scratch\")]}" | grep -q emptyDir && kubectl -n "$NS" exec ledger -c ledger -- sh -c "touch /scratch/.check && rm /scratch/.check" && [ "$(kubectl -n "$NS" get pod ledger -o jsonpath="{.spec.containers[?(@.name==\"ledger\")].volumeMounts[?(@.mountPath==\"/scratch\")].name}")" = "scratch" ]'
