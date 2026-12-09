#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-selfheal-03
CJ="kubectl -n $NS get cronjob report -o"
J=".spec.jobTemplate.spec"

check "CronJob report has the schedule */15 * * * *" bash -c "[ \"\$($CJ jsonpath='{.spec.schedule}')\" = '*/15 * * * *' ]"
check "CronJob report uses image busybox:1.36" bash -c "[ \"\$($CJ jsonpath='{$J.template.spec.containers[0].image}')\" = 'busybox:1.36' ]"
check "Job template has completions 2 and parallelism 2" bash -c "[ \"\$($CJ jsonpath='{$J.completions}/{$J.parallelism}')\" = '2/2' ]"
check "Job template has backoffLimit 3 and restartPolicy Never" bash -c "[ \"\$($CJ jsonpath='{$J.backoffLimit}/{$J.template.spec.restartPolicy}')\" = '3/Never' ]"
check "CronJob report keeps 2 successful Jobs" bash -c "[ \"\$($CJ jsonpath='{.spec.successfulJobsHistoryLimit}')\" = '2' ]"
check "Job report-now has finished with 2 successful Pods" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get job report-now -o jsonpath='{.status.succeeded}')\" = '2' ]"
