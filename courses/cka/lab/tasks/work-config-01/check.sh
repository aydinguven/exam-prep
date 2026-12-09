#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-config-01
K="kubectl -n $NS"

check "ConfigMap app-config holds APP_COLOR=blue and APP_MODE=prod" bash -c "[ \"\$($K get configmap app-config -o jsonpath='{.data.APP_COLOR}/{.data.APP_MODE}')\" = 'blue/prod' ]"
check "Secret db-creds holds username admin and password s3cr3t-pass" bash -c "[ \"\$($K get secret db-creds -o jsonpath='{.data.username}' | base64 -d)\" = 'admin' ] && [ \"\$($K get secret db-creds -o jsonpath='{.data.password}' | base64 -d)\" = 's3cr3t-pass' ]"
check "Pod app is Running" wait_for 30 bash -c "[ \"\$($K get pod app -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "Container has the environment variables APP_COLOR=blue and APP_MODE=prod" bash -c "[ \"\$($K exec app -- printenv APP_COLOR)\" = 'blue' ] && [ \"\$($K exec app -- printenv APP_MODE)\" = 'prod' ]"
check "Pod app mounts Secret db-creds as a volume" bash -c "$K get pod app -o jsonpath='{.spec.volumes[*].secret.secretName}' | grep -qw 'db-creds'"
check "File /etc/db/password in the container contains s3cr3t-pass" bash -c "[ \"\$($K exec app -- cat /etc/db/password)\" = 's3cr3t-pass' ]"
