#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-config-01
K="kubectl -n $NS"
# Setup created the Deployment with one container, so containers[0] is the container "web".
ENVPATH=".spec.template.spec.containers[0].env"

check "ConfigMap shop-settings holds currency=EUR, page_size=25 and banner=winter-sale" bash -c "[ \"\$($K get configmap shop-settings -o jsonpath='{.data.currency}/{.data.page_size}/{.data.banner}')\" = 'EUR/25/winter-sale' ]"
check "Deployment checkout reads CURRENCY from key currency of ConfigMap shop-settings" bash -c "[ \"\$($K get deployment checkout -o jsonpath='{$ENVPATH[?(@.name==\"CURRENCY\")].valueFrom.configMapKeyRef.name}/{$ENVPATH[?(@.name==\"CURRENCY\")].valueFrom.configMapKeyRef.key}')\" = 'shop-settings/currency' ]"
check "Deployment checkout reads PAGE_SIZE from key page_size of ConfigMap shop-settings" bash -c "[ \"\$($K get deployment checkout -o jsonpath='{$ENVPATH[?(@.name==\"PAGE_SIZE\")].valueFrom.configMapKeyRef.name}/{$ENVPATH[?(@.name==\"PAGE_SIZE\")].valueFrom.configMapKeyRef.key}')\" = 'shop-settings/page_size' ]"
check "Both replicas are updated and ready, and a running container has CURRENCY=EUR" wait_for 40 bash -c "[ \"\$($K get deployment checkout -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '2/2/2' ] && [ \"\$($K exec deploy/checkout -- printenv CURRENCY)\" = 'EUR' ]"
check "A running container has PAGE_SIZE=25" bash -c "[ \"\$($K exec deploy/checkout -- printenv PAGE_SIZE)\" = '25' ]"
