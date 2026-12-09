#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-12

check "Pod receipts is Running with the containers writer and tail, both busybox:1.36" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get pod receipts -o jsonpath="{.status.phase}/{.spec.containers[?(@.name==\"writer\")].image}/{.spec.containers[?(@.name==\"tail\")].image}")" = "Running/busybox:1.36/busybox:1.36" ]'
check "Volume logs is an emptyDir" bash -c 'kubectl -n "$NS" get pod receipts -o jsonpath="{.spec.volumes[?(@.name==\"logs\")]}" | grep -q emptyDir'
check "Both containers mount volume logs at /var/log/receipts" bash -c '[ "$(kubectl -n "$NS" get pod receipts -o jsonpath="{.spec.containers[?(@.name==\"writer\")].volumeMounts[?(@.mountPath==\"/var/log/receipts\")].name}/{.spec.containers[?(@.name==\"tail\")].volumeMounts[?(@.mountPath==\"/var/log/receipts\")].name}")" = "logs/logs" ]'
check "Container writer appends to /var/log/receipts/print.log" wait_for 20 bash -c 'kubectl -n "$NS" exec receipts -c writer -- cat /var/log/receipts/print.log | grep -q "receipt printed"'
check "The log of container tail shows the lines written by writer" wait_for 30 bash -c 'kubectl -n "$NS" logs receipts -c tail | grep -q "receipt printed"'
