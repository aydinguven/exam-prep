#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-helm-kustomize-03
export DIR=/opt/cka/arch-helm-kustomize-03
export B=/root/cka-backup/arch-helm-kustomize-03

check "The overlay builds and renders a Deployment named prod-web with image nginx:1.28" bash -c 'OUT="$(kubectl kustomize "$DIR/overlays/prod")" && printf "%s\n" "$OUT" | grep -Eq "^  name: prod-web\$" && printf "%s\n" "$OUT" | grep -Eq "image: \"?nginx:1\.28\"?\$"'
check "Deployment prod-web in arch-helm-kustomize-03 has 3 ready replicas" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get deployment prod-web -o jsonpath="{.spec.replicas}/{.status.readyReplicas}")" = "3/3" ]'
check "Deployment prod-web runs image nginx:1.28" bash -c '[ "$(kubectl -n "$NS" get deployment prod-web -o jsonpath="{.spec.template.spec.containers[0].image}")" = "nginx:1.28" ]'
check "Deployment prod-web and Service prod-web carry the label env=prod" bash -c '[ "$(kubectl -n "$NS" get deployment prod-web -o jsonpath="{.metadata.labels.env}")" = "prod" ] && [ "$(kubectl -n "$NS" get service prod-web -o jsonpath="{.metadata.labels.env}")" = "prod" ]'
check "Service prod-web has ready endpoints" wait_for 20 bash -c '[ -n "$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=prod-web -o jsonpath="{.items[*].endpoints[*].addresses[*]}")" ]'
check "The files in base are unchanged" bash -c 'cd "$DIR/base" && sha256sum -c --quiet "$B/base.sha256"'
