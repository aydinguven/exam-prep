#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-volumes-01

check "Pod cache is Running with the containers writer and reader both ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.spec.containers[*].name}' | tr ' ' '\n' | sort | xargs)\" = 'reader writer' ] && [ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.status.phase} {.status.containerStatuses[*].ready}')\" = 'Running true true' ]"
check "Volume scratch is a memory-backed emptyDir with sizeLimit 32Mi" bash -c "[ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.spec.volumes[?(@.name==\"scratch\")].emptyDir.medium}/{.spec.volumes[?(@.name==\"scratch\")].emptyDir.sizeLimit}')\" = 'Memory/32Mi' ]"
check "writer mounts scratch at /out and reader mounts it read-only at /in" bash -c "[ \"\$(kubectl -n $NS get pod cache -o jsonpath='{.spec.containers[?(@.name==\"writer\")].volumeMounts[?(@.name==\"scratch\")].mountPath} {.spec.containers[?(@.name==\"reader\")].volumeMounts[?(@.name==\"scratch\")].mountPath} {.spec.containers[?(@.name==\"reader\")].volumeMounts[?(@.name==\"scratch\")].readOnly}')\" = '/out /in true' ]"
check "Inside container reader, /in is a tmpfs (RAM) filesystem" bash -c "[ \"\$(kubectl -n $NS exec cache -c reader -- awk '\$2==\"/in\"{print \$3}' /proc/mounts)\" = 'tmpfs' ]"
check "reader sees the file written by writer in /in/now.txt and cannot write to /in" wait_for 10 bash -c "kubectl -n $NS exec cache -c reader -- test -s /in/now.txt && ! kubectl -n $NS exec cache -c reader -- touch /in/probe"
