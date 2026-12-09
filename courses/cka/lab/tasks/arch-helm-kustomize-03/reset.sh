#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace arch-helm-kustomize-03 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/arch-helm-kustomize-03 /root/cka-backup/arch-helm-kustomize-03
