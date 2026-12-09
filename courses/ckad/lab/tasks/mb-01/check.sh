#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-01

check "Job route-import runs image busybox:1.36" bash -c '[ "$(kubectl -n "$NS" get job route-import -o jsonpath="{.spec.template.spec.containers[*].image}")" = "busybox:1.36" ]'
check "The Job has completions 6 and parallelism 3" bash -c '[ "$(kubectl -n "$NS" get job route-import -o jsonpath="{.spec.completions}/{.spec.parallelism}")" = "6/3" ]'
check "The Job has backoffLimit 2 and ttlSecondsAfterFinished 86400" bash -c '[ "$(kubectl -n "$NS" get job route-import -o jsonpath="{.spec.backoffLimit}/{.spec.ttlSecondsAfterFinished}")" = "2/86400" ]'
check "The Job finished with 6 successful Pods" wait_for 20 bash -c '[ "$(kubectl -n "$NS" get job route-import -o jsonpath="{.status.succeeded}")" = "6" ]'
check "A Pod of the Job logged the line route batch imported" bash -c '[ "$(kubectl -n "$NS" logs job/route-import 2>/dev/null | head -n 1)" = "route batch imported" ]'
