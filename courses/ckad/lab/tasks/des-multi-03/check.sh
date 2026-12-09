#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-multi-03

check "Pod shop has exactly the regular containers producer and adapter, both with image busybox:1.36" bash -c "[ \"\$(kubectl -n $NS get pod shop -o jsonpath='{range .spec.containers[*]}{.name}={.image} {end}' | tr ' ' '\n' | sort | xargs)\" = 'adapter=busybox:1.36 producer=busybox:1.36' ]"
check "Volume feed is an emptyDir mounted at /var/log/shop in producer and at /input in adapter" bash -c "[ -n \"\$(kubectl -n $NS get pod shop -o jsonpath='{.spec.volumes[?(@.name==\"feed\")].emptyDir}')\" ] && [ \"\$(kubectl -n $NS get pod shop -o jsonpath='{.spec.containers[?(@.name==\"producer\")].volumeMounts[?(@.name==\"feed\")].mountPath} {.spec.containers[?(@.name==\"adapter\")].volumeMounts[?(@.name==\"feed\")].mountPath}')\" = '/var/log/shop /input' ]"
check "Pod shop is Running and both containers are ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod shop -o jsonpath='{.status.phase} {.status.containerStatuses[*].ready}')\" = 'Running true true' ]"
check "Container adapter sees the raw lines of producer in /input/raw.log" wait_for 20 kubectl -n $NS exec shop -c adapter -- grep -Eq '^[0-9]+ checkout 200$' /input/raw.log
check "kubectl logs for container adapter shows the lines in the new format" wait_for 30 bash -c "kubectl -n $NS logs shop -c adapter --tail=50 | grep -Eq '^time=[0-9]+ service=checkout code=200\$'"
