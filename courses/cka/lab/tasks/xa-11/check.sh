#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "ConfigMap app-config holds APP_MODE=production and LOG_LEVEL=info" bash -c '[ "$(kubectl -n xa-11 get configmap app-config -o jsonpath="{.data.APP_MODE}/{.data.LOG_LEVEL}")" = "production/info" ]'
check "Secret app-secret holds DB_USER=app and DB_PASSWORD=Xa11-s3cret" bash -c '[ "$(kubectl -n xa-11 get secret app-secret -o jsonpath="{.data.DB_USER}" | base64 -d)" = "app" ] && [ "$(kubectl -n xa-11 get secret app-secret -o jsonpath="{.data.DB_PASSWORD}" | base64 -d)" = "Xa11-s3cret" ]'
check "Pod consumer is Running with image busybox:1.36" bash -c '[ "$(kubectl -n xa-11 get pod consumer -o jsonpath="{.status.phase}/{.spec.containers[0].image}")" = "Running/busybox:1.36" ]'
check "The container has the environment variables APP_MODE=production and LOG_LEVEL=info" bash -c '[ "$(kubectl -n xa-11 exec consumer -- sh -c "echo \$APP_MODE/\$LOG_LEVEL")" = "production/info" ]'
check "The file /etc/app-secret/DB_PASSWORD in the container holds the password" bash -c '[ "$(kubectl -n xa-11 exec consumer -- cat /etc/app-secret/DB_PASSWORD)" = "Xa11-s3cret" ] && [ "$(kubectl -n xa-11 get pod consumer -o jsonpath="{.spec.volumes[*].secret.secretName}")" = "app-secret" ]'
