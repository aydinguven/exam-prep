#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-helm-kustomize-02

check "Release api is deployed and its history has at least 3 revisions" bash -c 'helm -n "$NS" list --deployed -q | grep -qx api && [ "$(helm -n "$NS" history api 2>/dev/null | tail -n +2 | wc -l)" -ge 3 ]'
check "An earlier revision of the release set image tag 1.28 and 4 replicas" bash -c 'for r in 2 3 4 5 6 7 8 9 10; do V="$(helm -n "$NS" get values api --revision "$r" -o json 2>/dev/null)" || continue; if printf "%s" "$V" | grep -Eq "\"tag\": *\"?1\.28\"?" && printf "%s" "$V" | grep -Eq "\"replicaCount\": *\"?4\"?"; then exit 0; fi; done; exit 1'
check "Deployment api-webapp runs image nginx:1.27" bash -c '[ "$(kubectl -n "$NS" get deployment api-webapp -o jsonpath="{.spec.template.spec.containers[0].image}")" = "nginx:1.27" ]'
check "Deployment api-webapp has 2 ready replicas" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get deployment api-webapp -o jsonpath="{.spec.replicas}/{.status.readyReplicas}/{.status.updatedReplicas}")" = "2/2/2" ]'
