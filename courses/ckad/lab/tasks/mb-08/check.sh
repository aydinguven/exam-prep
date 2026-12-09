#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-08
export DIR=/opt/ckad/mb-08
export OVERLAY=/opt/ckad/mb-08/overlays/prod

check "The overlay overlays/prod/kustomization.yaml uses the unchanged base and renders prod-parcel-api into namespace mb-08" bash -c '[ -f "$OVERLAY/kustomization.yaml" ] && grep -Eq "^[^#]*((\.\./)+base|/opt/ckad/mb-08/base)" "$OVERLAY/kustomization.yaml" && grep -q "^  name: parcel-api$" "$DIR/base/deployment.yaml" && grep -q "^  replicas: 1$" "$DIR/base/deployment.yaml" && grep -q "image: nginx:1.27$" "$DIR/base/deployment.yaml" && grep -q "^  name: parcel-api$" "$DIR/base/service.yaml" && [ "$(kubectl kustomize "$OVERLAY" 2>/dev/null | grep -Ec "^  name: prod-parcel-api$|^  namespace: mb-08$")" = "4" ]'
check "Deployment prod-parcel-api in namespace mb-08 has 3 replicas and all are ready" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get deployment prod-parcel-api -o jsonpath="{.spec.replicas}/{.status.readyReplicas}")" = "3/3" ]'
check "Deployment prod-parcel-api runs image nginx:1.28 in container api" bash -c '[ "$(kubectl -n "$NS" get deployment prod-parcel-api -o jsonpath="{.spec.template.spec.containers[?(@.name==\"api\")].image}")" = "nginx:1.28" ]'
check "Deployment prod-parcel-api and Service prod-parcel-api carry the label env=prod" bash -c '[ "$(kubectl -n "$NS" get deployment prod-parcel-api -o jsonpath="{.metadata.labels.env}")/$(kubectl -n "$NS" get service prod-parcel-api -o jsonpath="{.metadata.labels.env}")" = "prod/prod" ]'
check "Service prod-parcel-api has 3 endpoints" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=prod-parcel-api -o jsonpath="{.items[*].endpoints[*].addresses[*]}" | wc -w | tr -d " ")" = "3" ]'
