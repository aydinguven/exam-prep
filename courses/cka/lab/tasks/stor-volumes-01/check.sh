#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-volumes-01
K="kubectl -n $NS"

check "Pod shared is Running with containers writer and reader both ready" wait_for 30 bash -c "[ \"\$($K get pod shared -o jsonpath='{.status.phase}')\" = 'Running' ] && [ \"\$($K get pod shared -o jsonpath='{.status.containerStatuses[*].ready}')\" = 'true true' ] && [ \"\$($K get pod shared -o jsonpath='{.spec.containers[*].name}' | tr ' ' '\n' | sort | tr '\n' ' ')\" = 'reader writer ' ]"
check "Volume scratch is an emptyDir" bash -c '[ -n "$(kubectl -n stor-volumes-01 get pod shared -o jsonpath="{.spec.volumes[?(@.name==\"scratch\")].emptyDir}")" ]'
check "Container reader sees the data written by writer in /logs/out.log" wait_for 10 $K exec shared -c reader -- test -s /logs/out.log
check "Container reader cannot write to /logs" bash -c "$K exec shared -c reader -- test -s /logs/out.log && ! $K exec shared -c reader -- touch /logs/out.log"
