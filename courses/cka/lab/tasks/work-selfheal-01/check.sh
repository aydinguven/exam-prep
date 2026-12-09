#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-selfheal-01
D="kubectl -n $NS get deployment web -o"
C=".spec.template.spec.containers[0]"

check "Readiness probe is an HTTP GET on path / and port 80" bash -c "[ \"\$($D jsonpath='{$C.readinessProbe.httpGet.path}:{$C.readinessProbe.httpGet.port}')\" = '/:80' ]"
check "Readiness probe has initialDelaySeconds 5 and periodSeconds 10" bash -c "[ \"\$($D jsonpath='{$C.readinessProbe.initialDelaySeconds}/{$C.readinessProbe.periodSeconds}')\" = '5/10' ]"
check "Liveness probe is a TCP check on port 80" bash -c "[ \"\$($D jsonpath='{$C.livenessProbe.tcpSocket.port}')\" = '80' ]"
check "Liveness probe has initialDelaySeconds 15 and periodSeconds 20" bash -c "[ \"\$($D jsonpath='{$C.livenessProbe.initialDelaySeconds}/{$C.livenessProbe.periodSeconds}')\" = '15/20' ]"
check "Deployment web has 2 updated and ready replicas" wait_for 30 bash -c "[ \"\$($D jsonpath='{.status.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}')\" = '2/2/2' ]"
