#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-autoscale-01
H="kubectl -n $NS get horizontalpodautoscaler web -o"

check "HPA web targets Deployment web" bash -c "[ \"\$($H jsonpath='{.spec.scaleTargetRef.kind}/{.spec.scaleTargetRef.name}')\" = 'Deployment/web' ]"
check "HPA web has minReplicas 2 and maxReplicas 6" bash -c "[ \"\$($H jsonpath='{.spec.minReplicas}/{.spec.maxReplicas}')\" = '2/6' ]"
check "HPA web targets 60 percent average CPU utilization" bash -c '[ "$(kubectl -n work-autoscale-01 get horizontalpodautoscaler web -o jsonpath="{.spec.metrics[?(@.resource.name==\"cpu\")].resource.target.averageUtilization}")" = "60" ]'
check "Deployment web has been scaled to at least 2 replicas" wait_for 30 bash -c "$H name && [ \"\$(kubectl -n $NS get deployment web -o jsonpath='{.spec.replicas}')\" -ge 2 ]"
