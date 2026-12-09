#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-07

check "Pod depot-board has the init container render with image busybox:1.36, mounting volume board at /out" bash -c '[ "$(kubectl -n "$NS" get pod depot-board -o jsonpath="{.spec.initContainers[?(@.name==\"render\")].image} {.spec.initContainers[?(@.name==\"render\")].volumeMounts[?(@.name==\"board\")].mountPath}")" = "busybox:1.36 /out" ]'
check "Volume board is an emptyDir, mounted read-only at /usr/share/nginx/html in container web with image nginx:1.27" bash -c '[ -n "$(kubectl -n "$NS" get pod depot-board -o jsonpath="{.spec.volumes[?(@.name==\"board\")].emptyDir}")" ] && [ "$(kubectl -n "$NS" get pod depot-board -o jsonpath="{.spec.containers[?(@.name==\"web\")].image} {.spec.containers[?(@.name==\"web\")].volumeMounts[?(@.name==\"board\")].mountPath} {.spec.containers[?(@.name==\"web\")].volumeMounts[?(@.name==\"board\")].readOnly}")" = "nginx:1.27 /usr/share/nginx/html true" ]'
check "Init container render completed and container web is ready" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get pod depot-board -o jsonpath="{.status.initContainerStatuses[?(@.name==\"render\")].state.terminated.reason}/{.status.containerStatuses[?(@.name==\"web\")].ready}")" = "Completed/true" ]'
check "Inside the Pod, http://localhost/status.txt returns exactly the line depot hamburg-3 open, 14 bays free" wait_for 20 bash -c '[ "$(kubectl -n "$NS" exec depot-board -c web -- curl -s -m 3 http://localhost/status.txt 2>/dev/null | tr -d "\r")" = "depot hamburg-3 open, 14 bays free" ]'
