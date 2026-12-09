#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export PATH="$PATH:/usr/local/bin"
export NS=ma-13
export CHART=/opt/ckad/ma-13/newsletter

check "Release newsletter is deployed in namespace ma-13 at revision 2 or higher" bash -c 'helm -n "$NS" list --deployed -q | grep -qx newsletter && [ "$(helm -n "$NS" history newsletter 2>/dev/null | tail -n +2 | wc -l)" -ge 2 ]'
check "The release values set replicaCount 3 and image.tag 1.28, and the chart defaults are untouched" bash -c 'grep -q "^replicaCount: 1\$" "$CHART/values.yaml" && V="$(helm -n "$NS" get values newsletter -o json | tr -d "[:space:]")" && printf "%s" "$V" | grep -Eq "\"replicaCount\":\"?3\"?[,}]" && printf "%s" "$V" | grep -Eq "\"tag\":\"?1\.28\"?[,}]"'
check "The upgraded release still carries service.port 8080 and the Service listens on it" bash -c '[ "$(helm -n "$NS" history newsletter 2>/dev/null | tail -n +2 | wc -l)" -ge 2 ] && helm -n "$NS" get values newsletter -o json | tr -d "[:space:]" | grep -Eq "\"port\":\"?8080\"?[,}]" && [ "$(kubectl -n "$NS" get service newsletter-web -o jsonpath="{.spec.ports[0].port}")" = "8080" ]'
check "Deployment newsletter-web has 3 ready replicas of nginx:1.28" wait_for 90 bash -c '[ "$(kubectl -n "$NS" get deployment newsletter-web -o jsonpath="{.spec.replicas}/{.status.readyReplicas}/{.status.updatedReplicas}/{.spec.template.spec.containers[0].image}")" = "3/3/3/nginx:1.28" ]'
