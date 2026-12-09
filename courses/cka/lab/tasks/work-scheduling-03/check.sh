#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-scheduling-03
K="kubectl -n $NS"
Q="$K get resourcequota team-quota -o"

check "Deployment web has 3 ready replicas of image nginx:1.27" wait_for 30 bash -c "[ \"\$($K get deployment web -o jsonpath='{.spec.replicas}/{.status.readyReplicas}/{.spec.template.spec.containers[0].image}')\" = '3/3/nginx:1.27' ]"
check "ResourceQuota team-quota is unchanged and counts the Pods of web" wait_for 10 bash -c "[ \"\$($Q jsonpath='{.spec.hard.requests\.cpu}/{.spec.hard.requests\.memory}/{.spec.hard.limits\.cpu}/{.spec.hard.limits\.memory}')\" = '1/1Gi/2/2Gi' ] && U=\"\$($Q jsonpath='{.status.used.requests\.cpu}')\" && [ -n \"\$U\" ] && [ \"\$U\" != '0' ]"
