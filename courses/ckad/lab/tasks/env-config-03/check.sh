#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-03
K="kubectl -n $NS"
# Setup created the Deployment with one container, so containers[0] is the container "api".
REF=".spec.template.spec.containers[0].env[?(@.name==\"LOG_LEVEL\")].valueFrom.configMapKeyRef"
ROLLED="{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}"

check "ConfigMap api-settings has log_level warn and its other three keys unchanged" bash -c "[ \"\$($K get configmap api-settings -o jsonpath='{.data.log_level}/{.data.app\.properties}/{.data.limits\.conf}/{.data.notes\.txt}')\" = 'warn/upstream.timeout=30s/max_requests=50/internal-draft' ]"
check "Deployment api mounts ConfigMap api-settings and has 2 updated, ready replicas" wait_for 40 bash -c "[ \"\$($K get deployment api -o jsonpath='{.spec.template.spec.volumes[*].configMap.name}')\" = 'api-settings' ] && [ \"\$($K get deployment api -o jsonpath='$ROLLED')\" = '2/2/2' ]"
check "/etc/api/application.properties in the container holds the value of key app.properties" bash -c "[ \"\$($K exec deploy/api -- cat /etc/api/application.properties)\" = 'upstream.timeout=30s' ]"
check "/etc/api/limits/default.conf in the container holds the value of key limits.conf" bash -c "[ \"\$($K exec deploy/api -- cat /etc/api/limits/default.conf)\" = 'max_requests=50' ]"
check "No other key is projected: /etc/api lists only application.properties and limits" bash -c "[ \"\$($K exec deploy/api -- ls /etc/api | xargs)\" = 'application.properties limits' ]"
check "LOG_LEVEL is still read from key log_level of the ConfigMap and a running container sees warn" wait_for 20 bash -c "[ \"\$($K get deployment api -o jsonpath='{$REF.name}/{$REF.key}')\" = 'api-settings/log_level' ] && [ \"\$($K get deployment api -o jsonpath='$ROLLED')\" = '2/2/2' ] && [ \"\$($K exec deploy/api -- printenv LOG_LEVEL)\" = 'warn' ]"
