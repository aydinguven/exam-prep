#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-logs-03
F=/opt/cka/ts-logs-03/failed-image.txt

check "File /opt/cka/ts-logs-03/failed-image.txt names the image that could not be pulled" bash -c "tr -d '[:space:]\"' < $F | grep -Eq '^(docker\.io/library/)?nginx:1\.277\$'"
check "Deployment web runs image nginx:1.27" bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.27' ]"
check "Deployment web has 3 ready replicas" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy web -o jsonpath='{.status.readyReplicas}')\" = '3' ]"
check "No Pod of Deployment web is left waiting on an image pull" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pods -l app=web --no-headers | wc -l)\" -eq 3 ] && ! kubectl -n $NS get pods -l app=web --no-headers | grep -Eq 'ImagePull|ErrImage'"
