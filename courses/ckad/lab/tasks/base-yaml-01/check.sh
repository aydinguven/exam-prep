#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=base-yaml-01
F=/opt/ckad/base-yaml-01/app.yaml

check "The file /opt/ckad/base-yaml-01/app.yaml is accepted by the API server" kubectl apply --dry-run=server -f "$F"
check "Deployment notes has 2 replicas of httpd:2.4 and both are ready" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get deployment notes -o jsonpath='{.spec.replicas}/{.status.readyReplicas}/{.spec.template.spec.containers[?(@.name==\"web\")].image}')\" = '2/2/httpd:2.4' ]"
check "Container web declares container port 80" bash -c "[ \"\$(kubectl -n $NS get deployment notes -o jsonpath='{.spec.template.spec.containers[?(@.name==\"web\")].ports[*].containerPort}')\" = '80' ]"
check "Container web has the environment variable CACHE_TTL with the value 300" bash -c "[ \"\$(kubectl -n $NS get deployment notes -o jsonpath='{.spec.template.spec.containers[?(@.name==\"web\")].env[?(@.name==\"CACHE_TTL\")].value}')\" = '300' ]"
