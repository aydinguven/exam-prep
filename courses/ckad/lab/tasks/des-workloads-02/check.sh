#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-workloads-02
CJ="kubectl -n $NS get cronjob ledger-export -o"
J="kubectl -n $NS get job ledger-export-manual -o"
# What a Job runs (image, command, args), read from the Job and from the CronJob's template.
J_RUN="jsonpath='{.spec.template.spec.containers[*].image} {.spec.template.spec.containers[*].command} {.spec.template.spec.containers[*].args}'"
CJ_RUN="jsonpath='{.spec.jobTemplate.spec.template.spec.containers[*].image} {.spec.jobTemplate.spec.template.spec.containers[*].command} {.spec.jobTemplate.spec.template.spec.containers[*].args}'"

check "CronJob ledger-export has the schedule 30 2 * * *" bash -c "[ \"\$($CJ jsonpath='{.spec.schedule}')\" = '30 2 * * *' ]"
check "CronJob ledger-export runs image busybox:1.36" bash -c "[ \"\$($CJ jsonpath='{.spec.jobTemplate.spec.template.spec.containers[*].image}')\" = 'busybox:1.36' ]"
check "CronJob ledger-export has concurrencyPolicy Forbid and startingDeadlineSeconds 120" bash -c "[ \"\$($CJ jsonpath='{.spec.concurrencyPolicy}/{.spec.startingDeadlineSeconds}')\" = 'Forbid/120' ]"
check "CronJob ledger-export keeps 5 successful and 2 failed Jobs" bash -c "[ \"\$($CJ jsonpath='{.spec.successfulJobsHistoryLimit}/{.spec.failedJobsHistoryLimit}')\" = '5/2' ]"
check "Job ledger-export-manual was started from CronJob ledger-export" bash -c "$J name && { [ \"\$($J jsonpath='{.metadata.ownerReferences[?(@.kind==\"CronJob\")].name}')\" = 'ledger-export' ] || [ \"\$($J $J_RUN)\" = \"\$($CJ $CJ_RUN)\" ]; }"
check "Job ledger-export-manual completed successfully" wait_for 90 bash -c "[ \"\$($J jsonpath='{.status.succeeded}')\" = '1' ]"
check "The Pod of Job ledger-export-manual printed the line ledger exported" bash -c "[ \"\$(kubectl -n $NS logs job/ledger-export-manual | grep -cx 'ledger exported')\" = '1' ]"
