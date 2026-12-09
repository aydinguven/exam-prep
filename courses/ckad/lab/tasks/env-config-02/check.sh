#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-02
K="kubectl -n $NS"
FILE=/opt/ckad/env-config-02/health.conf

check "ConfigMap nginx-health has the key health.conf with the content of /opt/ckad/env-config-02/health.conf" bash -c "[ -s $FILE ] && [ \"\$($K get configmap nginx-health -o jsonpath='{.data.health\.conf}')\" = \"\$(cat $FILE)\" ]"
check "Pod edge is Running" wait_for 30 bash -c "[ \"\$($K get pod edge -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "Pod edge has a volume from ConfigMap nginx-health" bash -c "[ \"\$($K get pod edge -o jsonpath='{.spec.volumes[*].configMap.name}')\" = 'nginx-health' ]"
check "/etc/nginx/conf.d/health.conf in the container has the content of the file on cp1" bash -c "[ -s $FILE ] && [ \"\$($K exec edge -- cat /etc/nginx/conf.d/health.conf)\" = \"\$(cat $FILE)\" ]"
check "The default.conf of the image is still there: /etc/nginx/conf.d lists default.conf and health.conf" bash -c "[ \"\$($K exec edge -- ls /etc/nginx/conf.d | xargs)\" = 'default.conf health.conf' ]"
