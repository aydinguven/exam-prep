#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=base-kubectl-02
F=/opt/ckad/base-kubectl-02/shop.yaml
# Reads the file without creating anything: kubectl prints fields of the object it would send.
FILE="kubectl -n $NS create --dry-run=client -f $F"

check "The file /opt/ckad/base-kubectl-02/shop.yaml is a Deployment manifest named shop" bash -c "[ -s $F ] && [ \"\$($FILE -o jsonpath='{.kind}/{.metadata.name}')\" = 'Deployment/shop' ]"
check "In the file the Deployment has 3 replicas of image httpd:2.4 with container port 80" bash -c "[ -s $F ] && [ \"\$($FILE -o jsonpath='{.spec.replicas}/{.spec.template.spec.containers[*].image}/{.spec.template.spec.containers[*].ports[*].containerPort}')\" = '3/httpd:2.4/80' ]"
check "In the file the Pod template has the labels app=shop and tier=web" bash -c "[ -s $F ] && [ \"\$($FILE -o jsonpath='{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.tier}')\" = 'shop/web' ]"
check "Deployment shop in the cluster has 3 replicas of image httpd:2.4 with container port 80" bash -c "[ \"\$(kubectl -n $NS get deployment shop -o jsonpath='{.spec.replicas}/{.spec.template.spec.containers[*].image}/{.spec.template.spec.containers[*].ports[*].containerPort}')\" = '3/httpd:2.4/80' ]"
check "Deployment shop has 3 ready replicas" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get deployment shop -o jsonpath='{.status.readyReplicas}')\" = '3' ]"
check "The selector app=shop,tier=web finds exactly 3 running Pods" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pods -l app=shop,tier=web --field-selector=status.phase=Running --no-headers -o custom-columns=NAME:.metadata.name | wc -l)\" -eq 3 ]"
