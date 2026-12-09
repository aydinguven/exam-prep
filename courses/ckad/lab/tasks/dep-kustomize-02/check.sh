#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-kustomize-02
DIR=/opt/ckad/dep-kustomize-02

check "kustomization.yaml exists and renders Deployment and Service stage-ledger in namespace dep-kustomize-02 from the unchanged manifests" bash -c "[ -f $DIR/kustomization.yaml ] && grep -q '^  name: ledger\$' $DIR/deployment.yaml && grep -q '^  replicas: 1\$' $DIR/deployment.yaml && grep -q 'image: nginx:1.27\$' $DIR/deployment.yaml && grep -q '^  name: ledger\$' $DIR/service.yaml && [ \"\$(kubectl kustomize $DIR | grep -Ec '^  name: stage-ledger\$|^  namespace: dep-kustomize-02\$')\" = '4' ]"
check "Deployment stage-ledger in namespace dep-kustomize-02 has 2 replicas and both are ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deployment stage-ledger -o jsonpath='{.spec.replicas}/{.status.readyReplicas}')\" = '2/2' ]"
check "Deployment stage-ledger runs image nginx:1.28" bash -c "[ \"\$(kubectl -n $NS get deployment stage-ledger -o jsonpath='{.spec.template.spec.containers[?(@.name==\"web\")].image}')\" = 'nginx:1.28' ]"
check "Deployment stage-ledger and Service stage-ledger carry the label team=payments" bash -c "[ \"\$(kubectl -n $NS get deployment stage-ledger -o jsonpath='{.metadata.labels.team}')/\$(kubectl -n $NS get service stage-ledger -o jsonpath='{.metadata.labels.team}')\" = 'payments/payments' ]"
check "Service stage-ledger has 2 ready endpoints" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=stage-ledger -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
