#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=f-kubectl-01

check "Pod web runs image nginx:1.27" bash -c "[ \"\$(kubectl -n $NS get pod web -o jsonpath='{.spec.containers[0].image}')\" = 'nginx:1.27' ]"
check "Pod web has the labels app=web and tier=frontend" bash -c "[ \"\$(kubectl -n $NS get pod web -o jsonpath='{.metadata.labels.app}/{.metadata.labels.tier}')\" = 'web/frontend' ]"
check "The container has the environment variable MODE=demo" bash -c '[ "$(kubectl -n f-kubectl-01 get pod web -o jsonpath="{.spec.containers[0].env[?(@.name==\"MODE\")].value}")" = "demo" ]'
check "The container has the environment variable LOG_LEVEL=info" bash -c '[ "$(kubectl -n f-kubectl-01 get pod web -o jsonpath="{.spec.containers[0].env[?(@.name==\"LOG_LEVEL\")].value}")" = "info" ]'
check "Pod web is Ready" kubectl -n "$NS" wait --for=condition=Ready pod/web --timeout=60s
