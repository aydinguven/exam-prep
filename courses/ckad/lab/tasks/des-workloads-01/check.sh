#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-workloads-01
J="kubectl -n $NS get job invoice-batch -o"

check "Job invoice-batch uses image busybox:1.36" bash -c "[ \"\$($J jsonpath='{.spec.template.spec.containers[*].image}')\" = 'busybox:1.36' ]"
check "Job invoice-batch has completions 6 and parallelism 3" bash -c "[ \"\$($J jsonpath='{.spec.completions}/{.spec.parallelism}')\" = '6/3' ]"
check "Job invoice-batch has backoffLimit 2" bash -c "[ \"\$($J jsonpath='{.spec.backoffLimit}')\" = '2' ]"
check "Job invoice-batch finished with 6 successful Pods" wait_for 120 bash -c "[ \"\$($J jsonpath='{.status.succeeded}')\" = '6' ]"
check "Each of the 6 Pods printed the line invoice processed" bash -c "[ \"\$(kubectl -n $NS logs -l batch.kubernetes.io/job-name=invoice-batch --tail=-1 | grep -cx 'invoice processed')\" = '6' ]"
