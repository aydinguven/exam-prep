#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-multi-02
TPL=.spec.template.spec

check "Deployment ticker has log-tail as an init container with restartPolicy Always and image busybox:1.36" bash -c "[ \"\$(kubectl -n $NS get deploy ticker -o jsonpath='{$TPL.initContainers[?(@.name==\"log-tail\")].restartPolicy}/{$TPL.initContainers[?(@.name==\"log-tail\")].image}')\" = 'Always/busybox:1.36' ]"
check "log-tail mounts volume logs at /var/log/app, and app is still the only regular container" bash -c "[ \"\$(kubectl -n $NS get deploy ticker -o jsonpath='{$TPL.containers[*].name} {$TPL.initContainers[?(@.name==\"log-tail\")].volumeMounts[?(@.name==\"logs\")].mountPath}')\" = 'app /var/log/app' ]"
check "The new Pod is rolled out and ready with the sidecar log-tail started" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get pods -l app=ticker -o jsonpath='{.items[*].status.initContainerStatuses[?(@.name==\"log-tail\")].started}')\" = 'true' ] && [ \"\$(kubectl -n $NS get deploy ticker -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '1/1/1' ]"
check "kubectl logs for container log-tail shows the lines written by app" wait_for 60 bash -c "kubectl -n $NS logs deploy/ticker -c log-tail --tail=50 | grep -Eq 'ticker: order [0-9]+ processed'"
