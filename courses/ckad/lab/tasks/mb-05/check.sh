#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-05
export F=/opt/ckad/mb-05/invoice-jobs.yaml

check "The manifest uses no v1beta1 API version any more" bash -c '[ "$(grep -cE "^[^#]*v1beta1" "$F")" = "0" ]'
check "The manifest passes a server-side dry run and still defines CronJob invoice-export and PodDisruptionBudget invoice-api" bash -c '[ "$(kubectl -n "$NS" apply --dry-run=server -f "$F" -o name 2>/dev/null | sort | xargs)" = "cronjob.batch/invoice-export poddisruptionbudget.policy/invoice-api" ]'
check "CronJob invoice-export exists in mb-05 with schedule 15 4 1 * * and image busybox:1.36" bash -c '[ "$(kubectl -n "$NS" get cronjob invoice-export -o jsonpath="{.spec.schedule}|{.spec.jobTemplate.spec.template.spec.containers[0].image}")" = "15 4 1 * *|busybox:1.36" ]'
check "PodDisruptionBudget invoice-api exists in mb-05 with minAvailable 1 for the Pods labelled app=invoice-api" bash -c '[ "$(kubectl -n "$NS" get poddisruptionbudget invoice-api -o jsonpath="{.spec.minAvailable}/{.spec.selector.matchLabels.app}")" = "1/invoice-api" ]'
