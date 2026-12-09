#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-kustomize-01
DIR=/opt/ckad/dep-kustomize-01

check "/opt/ckad/dep-kustomize-01/prod.yaml holds the rendered prod overlay (a Deployment and a Service named prod-api)" bash -c "[ \"\$(grep -Ec '^ *name: prod-api\$' $DIR/prod.yaml)\" = '2' ]"
check "Deployment prod-api in namespace dep-kustomize-01 has 3 replicas and all are ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deployment prod-api -o jsonpath='{.spec.replicas}/{.status.readyReplicas}')\" = '3/3' ]"
check "Deployment prod-api runs image nginx:1.28" bash -c "[ \"\$(kubectl -n $NS get deployment prod-api -o jsonpath='{.spec.template.spec.containers[?(@.name==\"api\")].image}')\" = 'nginx:1.28' ]"
check "Deployment prod-api carries the label env=prod and reads ConfigMap prod-api-settings" bash -c "[ \"\$(kubectl -n $NS get deployment prod-api -o jsonpath='{.metadata.labels.env}/{.spec.template.spec.containers[?(@.name==\"api\")].envFrom[*].configMapRef.name}')\" = 'prod/prod-api-settings' ]"
check "Service prod-api has 3 ready endpoints" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=prod-api -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 3 ]"
check "Only the prod variant is deployed in the namespace" bash -c "[ \"\$(kubectl -n $NS get deployments,services,configmaps -l app.kubernetes.io/part-of=dep-kustomize-01 -o name | sort | xargs)\" = 'configmap/prod-api-settings deployment.apps/prod-api service/prod-api' ]"
