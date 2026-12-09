#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-02

check "CronJob stock-report is scheduled every 15 minutes" bash -c '[ "$(kubectl -n "$NS" get cronjob stock-report -o jsonpath="{.spec.schedule}")" = "*/15 * * * *" ]'
check "The container of the CronJob uses image busybox:1.36" bash -c '[ "$(kubectl -n "$NS" get cronjob stock-report -o jsonpath="{.spec.jobTemplate.spec.template.spec.containers[*].image}")" = "busybox:1.36" ]'
check "concurrencyPolicy is Forbid" bash -c '[ "$(kubectl -n "$NS" get cronjob stock-report -o jsonpath="{.spec.concurrencyPolicy}")" = "Forbid" ]'
check "The history limits are 5 successful and 2 failed Jobs" bash -c '[ "$(kubectl -n "$NS" get cronjob stock-report -o jsonpath="{.spec.successfulJobsHistoryLimit}/{.spec.failedJobsHistoryLimit}")" = "5/2" ]'
check "The Job template sets activeDeadlineSeconds to 30" bash -c '[ "$(kubectl -n "$NS" get cronjob stock-report -o jsonpath="{.spec.jobTemplate.spec.activeDeadlineSeconds}")" = "30" ]'
check "A Job started from the CronJob completes and logs stock-report-ok" bash -c 'kubectl -n "$NS" delete job check-run --ignore-not-found --wait=true --timeout=30s; kubectl -n "$NS" create job check-run --from=cronjob/stock-report && kubectl -n "$NS" wait --for=condition=complete job/check-run --timeout=60s; out="$(kubectl -n "$NS" logs job/check-run 2>/dev/null)"; kubectl -n "$NS" delete job check-run --ignore-not-found --wait=false; [ "$out" = "stock-report-ok" ]'
