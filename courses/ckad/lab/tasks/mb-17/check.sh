#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-17

check "Pod scan-buffer is Running with the containers collector and shipper both ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod scan-buffer -o jsonpath='{.spec.containers[*].name}' | tr ' ' '\n' | sort | xargs)\" = 'collector shipper' ] && [ \"\$(kubectl -n $NS get pod scan-buffer -o jsonpath='{.status.phase} {.status.containerStatuses[*].ready}')\" = 'Running true true' ]"
check "Volume spool is a memory-backed emptyDir with sizeLimit 24Mi" bash -c "[ \"\$(kubectl -n $NS get pod scan-buffer -o jsonpath='{.spec.volumes[?(@.name==\"spool\")].emptyDir.medium}/{.spec.volumes[?(@.name==\"spool\")].emptyDir.sizeLimit}')\" = 'Memory/24Mi' ]"
check "collector mounts spool at /spool and shipper mounts it read-only at /incoming" bash -c "[ \"\$(kubectl -n $NS get pod scan-buffer -o jsonpath='{.spec.containers[?(@.name==\"collector\")].volumeMounts[?(@.name==\"spool\")].mountPath} {.spec.containers[?(@.name==\"shipper\")].volumeMounts[?(@.name==\"spool\")].mountPath} {.spec.containers[?(@.name==\"shipper\")].volumeMounts[?(@.name==\"spool\")].readOnly}')\" = '/spool /incoming true' ]"
check "shipper reads batch 7731 ready from /incoming/batch.txt, on a tmpfs, and cannot write to /incoming" wait_for 20 bash -c "[ \"\$(kubectl -n $NS exec scan-buffer -c shipper -- cat /incoming/batch.txt)|\$(kubectl -n $NS exec scan-buffer -c shipper -- grep -c ' /incoming tmpfs ' /proc/mounts)\" = 'batch 7731 ready|1' ] && ! kubectl -n $NS exec scan-buffer -c shipper -- touch /incoming/probe"
