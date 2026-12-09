#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-01

check "ConfigMap catalog-config holds STORE_REGION=north and SHELF_COUNT=24" bash -c "[ \"\$(kubectl -n $NS get configmap catalog-config -o jsonpath='{.data.STORE_REGION}/{.data.SHELF_COUNT}')\" = 'north/24' ]"
check "Secret catalog-db holds DB_USER=reader and DB_PASSWORD=p4ges-and-ink" bash -c "[ \"\$(kubectl -n $NS get secret catalog-db -o jsonpath='{.data.DB_USER}' | base64 -d)/\$(kubectl -n $NS get secret catalog-db -o jsonpath='{.data.DB_PASSWORD}' | base64 -d)\" = 'reader/p4ges-and-ink' ]"
check "Container catalog takes REGION from key STORE_REGION of ConfigMap catalog-config" bash -c "[ \"\$(kubectl -n $NS get deploy catalog -o jsonpath='{.spec.template.spec.containers[?(@.name==\"catalog\")].env[?(@.name==\"REGION\")].valueFrom.configMapKeyRef.name}/{.spec.template.spec.containers[?(@.name==\"catalog\")].env[?(@.name==\"REGION\")].valueFrom.configMapKeyRef.key}')\" = 'catalog-config/STORE_REGION' ]"
check "Container catalog takes DB_PASS from key DB_PASSWORD of Secret catalog-db" bash -c "[ \"\$(kubectl -n $NS get deploy catalog -o jsonpath='{.spec.template.spec.containers[?(@.name==\"catalog\")].env[?(@.name==\"DB_PASS\")].valueFrom.secretKeyRef.name}/{.spec.template.spec.containers[?(@.name==\"catalog\")].env[?(@.name==\"DB_PASS\")].valueFrom.secretKeyRef.key}')\" = 'catalog-db/DB_PASSWORD' ]"
check "Both replicas of Deployment catalog are updated and ready with REGION=north in the container" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy catalog -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '2/2/2' ] && [ \"\$(kubectl -n $NS exec deploy/catalog -c catalog -- printenv REGION)\" = 'north' ]"
check "A running container has DB_PASS=p4ges-and-ink" wait_for 30 bash -c "[ \"\$(kubectl -n $NS exec deploy/catalog -c catalog -- printenv DB_PASS)\" = 'p4ges-and-ink' ]"
