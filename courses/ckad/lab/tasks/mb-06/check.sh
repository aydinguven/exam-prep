#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-06

check "Container telemetry requests 100m CPU and 64Mi memory" bash -c '[ "$(kubectl -n "$NS" get deployment fleet-telemetry -o jsonpath="{.spec.template.spec.containers[?(@.name==\"telemetry\")].resources.requests.cpu}/{.spec.template.spec.containers[?(@.name==\"telemetry\")].resources.requests.memory}")" = "100m/64Mi" ]'
check "Container telemetry is limited to 200m CPU and 256Mi memory" bash -c '[ "$(kubectl -n "$NS" get deployment fleet-telemetry -o jsonpath="{.spec.template.spec.containers[?(@.name==\"telemetry\")].resources.limits.cpu}/{.spec.template.spec.containers[?(@.name==\"telemetry\")].resources.limits.memory}")" = "200m/256Mi" ]'
check "Deployment fleet-telemetry has 2 ready replicas and LimitRange fleet-limits still has its original minimum and maximum" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get deployment fleet-telemetry -o jsonpath="{.status.updatedReplicas}/{.status.readyReplicas}")" = "2/2" ] && [ "$(kubectl -n "$NS" get limitrange fleet-limits -o jsonpath="{.spec.limits[*].type} {.spec.limits[*].min.cpu}/{.spec.limits[*].min.memory} {.spec.limits[*].max.cpu}/{.spec.limits[*].max.memory}")" = "Container 50m/64Mi 500m/256Mi" ]'
