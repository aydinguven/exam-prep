#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=f-kubectl-02
F=/opt/cka/f-kubectl-02/api.yaml

check "File /opt/cka/f-kubectl-02/api.yaml is a valid Deployment manifest named api" bash -c "[ -s $F ] && [ \"\$(kubectl -n $NS create --dry-run=client -f $F -o jsonpath='{.kind}/{.metadata.name}')\" = 'Deployment/api' ]"
check "In the file the container is named server and uses image httpd:2.4" bash -c "[ -s $F ] && [ \"\$(kubectl -n $NS create --dry-run=client -f $F -o jsonpath='{.spec.template.spec.containers[0].name}/{.spec.template.spec.containers[0].image}')\" = 'server/httpd:2.4' ]"
check "Deployment api in the cluster has a container named server with image httpd:2.4" bash -c "[ \"\$(kubectl -n $NS get deployment api -o jsonpath='{.spec.template.spec.containers[0].name}/{.spec.template.spec.containers[0].image}')\" = 'server/httpd:2.4' ]"
check "Deployment api has 2 ready replicas" kubectl -n "$NS" wait --for=jsonpath='{.status.readyReplicas}'=2 deployment/api --timeout=60s
