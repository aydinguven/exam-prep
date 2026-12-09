#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-helm-kustomize-01
export CHART=/opt/cka/arch-helm-kustomize-01/webapp

check "Release web is deployed in namespace arch-helm-kustomize-01" bash -c 'helm -n "$NS" list --deployed -q | grep -qx web'
check "Deployment web-webapp has 3 ready replicas" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get deployment web-webapp -o jsonpath="{.spec.replicas}/{.status.readyReplicas}")" = "3/3" ]'
check "Deployment web-webapp runs image nginx:1.28" bash -c '[ "$(kubectl -n "$NS" get deployment web-webapp -o jsonpath="{.spec.template.spec.containers[0].image}")" = "nginx:1.28" ]'
check "Service web-webapp is of type NodePort" bash -c '[ "$(kubectl -n "$NS" get service web-webapp -o jsonpath="{.spec.type}")" = "NodePort" ]'
check "The values were given at install time and the chart defaults are unchanged" bash -c 'grep -q "^replicaCount: 1\$" "$CHART/values.yaml" && grep -q "type: ClusterIP\$" "$CHART/values.yaml" && helm -n "$NS" get values web -o json | grep -Eq "\"replicaCount\": *\"?3\"?"'
