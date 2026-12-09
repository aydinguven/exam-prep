#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-config-02
K="kubectl -n $NS"

check "Deployment web has 2 ready replicas" wait_for 30 bash -c "[ \"\$($K get deployment web -o jsonpath='{.status.readyReplicas}/{.status.updatedReplicas}')\" = '2/2' ]"
check "Container has APP_MODE=production" bash -c "[ \"\$($K exec deploy/web -- printenv APP_MODE)\" = 'production' ]"
check "Container still has LOG_LEVEL=info" bash -c "[ \"\$($K exec deploy/web -- printenv LOG_LEVEL)\" = 'info' ]"
check "APP_MODE is still read from ConfigMap web-settings" bash -c '[ "$(kubectl -n work-config-02 get deployment web -o jsonpath="{.spec.template.spec.containers[0].env[?(@.name==\"APP_MODE\")].valueFrom.configMapKeyRef.name}")" = "web-settings" ]'
