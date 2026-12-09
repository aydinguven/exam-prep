#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=f-yaml-01
F=/opt/cka/f-yaml-01/app.yaml

check "The file /opt/cka/f-yaml-01/app.yaml is accepted by the API server" kubectl apply --dry-run=server -f "$F"
check "Deployment app has 2 ready replicas of nginx:1.27" bash -c "[ \"\$(kubectl -n $NS get deployment app -o jsonpath='{.spec.replicas}/{.spec.template.spec.containers[0].image}')\" = '2/nginx:1.27' ] && kubectl -n $NS wait --for=jsonpath='{.status.readyReplicas}'=2 deployment/app --timeout=60s"
check "Container web has the environment variable APP_PORT=8080" bash -c '[ "$(kubectl -n f-yaml-01 get deployment app -o jsonpath="{.spec.template.spec.containers[?(@.name==\"web\")].env[?(@.name==\"APP_PORT\")].value}")" = "8080" ]'
