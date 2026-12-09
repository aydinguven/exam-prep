#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-deprecations-01
DIR=/opt/ckad/obs-deprecations-01

check "File /opt/ckad/obs-deprecations-01/cronjob.yaml uses apiVersion batch/v1" bash -c "[ \"\$(awk '/^apiVersion:/ {print \$2; exit}' $DIR/cronjob.yaml | tr -d \"[:space:]'\\\"\")\" = 'batch/v1' ]"
check "CronJob report exists in namespace obs-deprecations-01 and runs every 15 minutes" bash -c "[ \"\$(kubectl -n $NS get cronjob report -o jsonpath='{.spec.schedule}')\" = '*/15 * * * *' ]"
check "CronJob report runs image busybox:1.36 with concurrencyPolicy Forbid" bash -c "[ \"\$(kubectl -n $NS get cronjob report -o jsonpath='{.spec.jobTemplate.spec.template.spec.containers[?(@.name==\"report\")].image}/{.spec.concurrencyPolicy}')\" = 'busybox:1.36/Forbid' ]"
