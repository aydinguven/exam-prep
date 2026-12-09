#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-17
RUN="timeout 60 kubectl -n $NS run --rm -i --restart=Never --image=busybox:1.36"
DEL="kubectl -n $NS delete pod --ignore-not-found --timeout=20s"

check "Deployment api uses the image nginx:1.27" bash -c "[ \"\$(kubectl -n $NS get deployment api -o jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.27' ]"
check "The readiness probe is still an HTTP GET on path / and now targets port 80" bash -c "[ \"\$(kubectl -n $NS get deployment api -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.httpGet.path} {.spec.template.spec.containers[0].readinessProbe.httpGet.port}')\" = '/ 80' ]"
check "Deployment api has 2 ready, up-to-date replicas" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get deployment api -o jsonpath='{.status.readyReplicas} {.status.updatedReplicas} {.status.replicas}')\" = '2 2 2' ]"
check "Service api answers on port 80 from inside the cluster" bash -c "$DEL xb17-probe-a; $RUN xb17-probe-a -- wget -qO- -T 3 http://api </dev/null; rc=\$?; $DEL xb17-probe-a; exit \$rc"
