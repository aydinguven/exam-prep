#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-02
D="kubectl -n $NS get deployment inventory -o"
C='.spec.template.spec.containers[?(@.name=="api")]'
# Samples the Pods that already carry the corrected probe (name, probe port, restart count,
# Ready) twice, 20 seconds apart. Both samples must be equal and show 2 ready Pods.
STABLE='s() { kubectl -n obs-probes-02 get pods -l app=inventory -o jsonpath="{range .items[*]}{.metadata.name} {.spec.containers[0].livenessProbe.httpGet.port} {.status.containerStatuses[0].restartCount} {.status.conditions[?(@.type==\"Ready\")].status}{\"\\n\"}{end}" | grep " 8080 " | sort; }; a="$(s)"; sleep 20; b="$(s)"; [ "$a" = "$b" ] && [ "$(printf "%s\n" "$b" | grep -c " True")" = "2" ]'

check "The liveness probe is still an HTTP GET on path /healthz and now uses port 8080" bash -c "[ \"\$($D jsonpath='{$C.livenessProbe.httpGet.path}:{$C.livenessProbe.httpGet.port}')\" = '/healthz:8080' ]"
check "The corrected liveness probe kept its timing values and the readiness probe is unchanged" bash -c "[ \"\$($D jsonpath='{$C.livenessProbe.httpGet.port} {$C.livenessProbe.initialDelaySeconds}/{$C.livenessProbe.periodSeconds}/{$C.livenessProbe.failureThreshold} {$C.readinessProbe.httpGet.path}:{$C.readinessProbe.httpGet.port}/{$C.readinessProbe.periodSeconds}')\" = '8080 5/5/2 /healthz:8080/5' ]"
check "Both replicas run with the corrected probe and are ready" wait_for 90 bash -c "[ \"\$($D jsonpath='{.metadata.generation}')\" = \"\$($D jsonpath='{.status.observedGeneration}')\" ] && [ \"\$($D jsonpath='{$C.livenessProbe.httpGet.port} {.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '8080 2/2/2' ]"
check "The Pods with the corrected probe stay ready for 20 seconds without a restart" bash -c "$STABLE"
