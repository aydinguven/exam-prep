#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "HPA worker targets Deployment worker" bash -c '[ "$(kubectl -n xa-17 get hpa worker -o jsonpath="{.spec.scaleTargetRef.kind}/{.spec.scaleTargetRef.name}")" = "Deployment/worker" ]'
check "HPA worker has minReplicas 2 and maxReplicas 6" bash -c '[ "$(kubectl -n xa-17 get hpa worker -o jsonpath="{.spec.minReplicas}/{.spec.maxReplicas}")" = "2/6" ]'
check "The metric is CPU with an average utilization target of 60" bash -c '[ "$(kubectl -n xa-17 get hpa worker -o jsonpath="{.spec.metrics[0].resource.name}/{.spec.metrics[0].resource.target.type}/{.spec.metrics[0].resource.target.averageUtilization}")" = "cpu/Utilization/60" ]'
check "The scale-down stabilization window is 30 seconds" bash -c '[ "$(kubectl -n xa-17 get hpa worker -o jsonpath="{.spec.behavior.scaleDown.stabilizationWindowSeconds}")" = "30" ]'
check "The HPA has scaled Deployment worker to at least 2 replicas" wait_for 40 bash -c 'kubectl -n xa-17 get hpa worker && [ "$(kubectl -n xa-17 get deploy worker -o jsonpath="{.spec.replicas}")" -ge 2 ]'
