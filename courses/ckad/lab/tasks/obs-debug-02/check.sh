#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-02

check "Deployment mailer has 2 of 2 replicas updated and ready, still with image busybox:1.36" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy mailer -o jsonpath='{.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.spec.template.spec.containers[?(@.name==\"mailer\")].image}')\" = '2/2/2/busybox:1.36' ]"
check "The container of a mailer Pod has SMTP_HOST=smtp.internal.example and SMTP_PORT=2525" wait_for 20 bash -c "[ \"\$(kubectl -n $NS exec deploy/mailer -c mailer -- printenv SMTP_HOST SMTP_PORT | xargs)\" = 'smtp.internal.example 2525' ]"
check "The Pods are ready while ConfigMap mailer-settings still has exactly its two original entries" bash -c "[ \"\$(kubectl -n $NS get deploy mailer -o jsonpath='{.status.readyReplicas}') \$(kubectl -n $NS get configmap mailer-settings -o json | jq -r '.data | to_entries | map(.key + \"=\" + .value) | join(\" \")')\" = '2 SMTP_HOST=smtp.internal.example SMTP_PORT=2525' ]"
