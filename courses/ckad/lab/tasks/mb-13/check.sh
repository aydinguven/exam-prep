#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-13

check "Release north is deployed with the values of revision 2 (image.tag 1.28, replicaCount 2, region north)" bash -c "[ \"\$(helm -n $NS list --deployed -q --filter '^north\$')\" = 'north' ] && [ \"\$(helm -n $NS get values north -o json | jq -r '\"\(.image.tag)/\(.replicaCount)/\(.region)\"')\" = '1.28/2/north' ]"
check "Deployment north-tracker runs nginx:1.28 with 2 replicas, all updated and ready" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get deployment north-tracker -o jsonpath='{.spec.template.spec.containers[?(@.name==\"tracker\")].image} {.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = 'nginx:1.28 2/2/2/2' ]"
check "Release south is uninstalled and has no release history left" bash -c "helm -n $NS list -q >/dev/null && [ \"\$(helm -n $NS list -q | grep -cx south)/\$(helm -n $NS history south -o json 2>/dev/null | jq length 2>/dev/null | grep . || echo 0)\" = '0/0' ]"
check "No Deployment, Service or ConfigMap of release south is left" wait_for 30 bash -c "set -o pipefail; [\"\$(kubectl -n $NS get deployments,services,configmaps -l app.kubernetes.io/instance=south -o name | wc -l | tr -d ' ')\" = '0' ]"
