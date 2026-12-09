#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-05

check "Container web has a readiness probe with HTTP GET /ready on port 80" bash -c '[ "$(kubectl -n "$NS" get deploy reviews -o jsonpath="{.spec.template.spec.containers[?(@.name==\"web\")].readinessProbe.httpGet.path}:{.spec.template.spec.containers[?(@.name==\"web\")].readinessProbe.httpGet.port}")" = "/ready:80" ]'
check "The readiness probe runs every 5 seconds" bash -c '[ "$(kubectl -n "$NS" get deploy reviews -o jsonpath="{.spec.template.spec.containers[?(@.name==\"web\")].readinessProbe.periodSeconds}")" = "5" ]'
check "Container web has a liveness probe with a TCP check on port 80 and an initial delay of 15 seconds" bash -c '[ "$(kubectl -n "$NS" get deploy reviews -o jsonpath="{.spec.template.spec.containers[?(@.name==\"web\")].livenessProbe.tcpSocket.port}/{.spec.template.spec.containers[?(@.name==\"web\")].livenessProbe.initialDelaySeconds}")" = "80/15" ]'
check "Both replicas are updated and ready with the probes in place" wait_for 90 bash -c '[ "$(kubectl -n "$NS" get deploy reviews -o jsonpath="{.spec.template.spec.containers[?(@.name==\"web\")].readinessProbe.httpGet.path}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}")" = "/ready/2/2/2" ]'
