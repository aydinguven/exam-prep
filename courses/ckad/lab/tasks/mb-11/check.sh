#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-11
# jsonpath: container portal in the Pod template of the Deployment
export C='.spec.template.spec.containers[?(@.name=="portal")]'

check "The readiness probe of container portal is an HTTP GET on path / and port 80, still with periodSeconds 5 and failureThreshold 3" bash -c '[ "$(kubectl -n "$NS" get deployment courier-portal -o jsonpath="{$C.readinessProbe.httpGet.path}:{$C.readinessProbe.httpGet.port}/{$C.readinessProbe.periodSeconds}/{$C.readinessProbe.failureThreshold}")" = "/:80/5/3" ]'
check "Container portal has a startup probe that opens a TCP connection to port 80 with periodSeconds 4 and failureThreshold 30" bash -c '[ "$(kubectl -n "$NS" get deployment courier-portal -o jsonpath="{$C.startupProbe.tcpSocket.port}/{$C.startupProbe.periodSeconds}/{$C.startupProbe.failureThreshold}")" = "80/4/30" ]'
check "Deployment courier-portal is rolled out with 2 updated and ready replicas" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get deployment courier-portal -o jsonpath="{.metadata.generation}")" = "$(kubectl -n "$NS" get deployment courier-portal -o jsonpath="{.status.observedGeneration}")" ] && [ "$(kubectl -n "$NS" get deployment courier-portal -o jsonpath="{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}")" = "2/2/2" ]'
