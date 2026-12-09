#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-07
DIR=/opt/cka/xb-07
B=/root/cka-backup/xb-07

check "Deployment prod-web has 3 ready replicas in namespace xb-07 and the base files are unchanged" wait_for 90 bash -c "cd $DIR && sha256sum -c --quiet $B/base.sha256 && [ \"\$(kubectl -n $NS get deployment prod-web -o jsonpath='{.spec.replicas} {.status.readyReplicas}')\" = '3 3' ]"
check "Deployment prod-web runs image nginx:1.28" bash -c "[ \"\$(kubectl -n $NS get deployment prod-web -o jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.28' ]"
check "Deployment and Service prod-web carry the label env=prod" bash -c "[ \"\$(kubectl -n $NS get deployment prod-web -o jsonpath='{.metadata.labels.env}')\" = 'prod' ] && [ \"\$(kubectl -n $NS get service prod-web -o jsonpath='{.metadata.labels.env}')\" = 'prod' ]"
check "Service prod-web has ready endpoints" wait_for 30 bash -c "kubectl -n $NS get endpointslices -l kubernetes.io/service-name=prod-web -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | grep -q '[0-9]'"
check "The overlay generates ConfigMap web-config and the Pods see MODE=production" bash -c "kubectl kustomize $DIR/overlays/prod | grep -Eq '^ +MODE: \"?production\"?\$' && [ \"\$(kubectl -n $NS exec deploy/prod-web -- printenv MODE)\" = 'production' ]"
