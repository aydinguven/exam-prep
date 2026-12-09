#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-03
P="kubectl -n $NS get pod warehouse -o"
C='.spec.containers[?(@.name=="api")]'
CMD='sleep 30; mkdir -p /www; echo ok > /www/ready; exec httpd -f -p 8080 -h /www'

check "Startup probe of container api is an HTTP GET on path /ready and port 8080" bash -c "[ \"\$($P jsonpath='{$C.startupProbe.httpGet.path}:{$C.startupProbe.httpGet.port}')\" = '/ready:8080' ]"
check "The startup probe allows exactly 90 seconds (periodSeconds 5, failureThreshold 18, no initial delay)" bash -c "[ \"\$($P jsonpath='{$C.startupProbe.periodSeconds}/{$C.startupProbe.failureThreshold}/{$C.startupProbe.initialDelaySeconds}')\" = '5/18/' ]"
check "Readiness probe of container api runs cat /www/ready every 5 seconds" bash -c "[ \"\$($P jsonpath='{$C.readinessProbe.exec.command[*]}/{$C.readinessProbe.periodSeconds}')\" = 'cat /www/ready/5' ]"
check "The command and the liveness probe of container api are unchanged" bash -c "[ \"\$($P jsonpath='{$C.command[2]}')\" = '$CMD' ] && [ \"\$($P jsonpath='{$C.livenessProbe.httpGet.path}:{$C.livenessProbe.httpGet.port}/{$C.livenessProbe.periodSeconds}/{$C.livenessProbe.failureThreshold}')\" = '/ready:8080/5/2' ]"
check "Pod warehouse is ready and its container has never restarted" wait_for 80 bash -c "[ \"\$($P jsonpath='{.status.conditions[?(@.type==\"Ready\")].status}/{.status.containerStatuses[0].restartCount}')\" = 'True/0' ]"
