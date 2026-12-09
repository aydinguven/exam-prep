#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-01
D="kubectl -n $NS get deployment storefront -o"
C='.spec.template.spec.containers[?(@.name=="web")]'

check "Readiness probe of container web is an HTTP GET on path /index.html and port 80" bash -c "[ \"\$($D jsonpath='{$C.readinessProbe.httpGet.path}:{$C.readinessProbe.httpGet.port}')\" = '/index.html:80' ]"
check "Readiness probe has initialDelaySeconds 3, periodSeconds 5 and failureThreshold 2" bash -c "[ \"\$($D jsonpath='{$C.readinessProbe.initialDelaySeconds}/{$C.readinessProbe.periodSeconds}/{$C.readinessProbe.failureThreshold}')\" = '3/5/2' ]"
check "Liveness probe of container web is a TCP check on port 80" bash -c "[ \"\$($D jsonpath='{$C.livenessProbe.tcpSocket.port}')\" = '80' ]"
check "Liveness probe has initialDelaySeconds 10, periodSeconds 15 and timeoutSeconds 2" bash -c "[ \"\$($D jsonpath='{$C.livenessProbe.initialDelaySeconds}/{$C.livenessProbe.periodSeconds}/{$C.livenessProbe.timeoutSeconds}')\" = '10/15/2' ]"
check "All 3 replicas run with both probes and are ready" wait_for 90 bash -c "[ \"\$($D jsonpath='{.metadata.generation}')\" = \"\$($D jsonpath='{.status.observedGeneration}')\" ] && [ \"\$($D jsonpath='{$C.readinessProbe.httpGet.path} {$C.livenessProbe.tcpSocket.port} {.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '/index.html 80 3/3/3' ]"
