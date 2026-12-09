#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Deleting the CRD also deletes every Cache object.
kubectl delete crd caches.arch-crd-02.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1
kubectl delete clusterrolebinding arch-crd-02-cache-operator --ignore-not-found >/dev/null
kubectl delete clusterrole arch-crd-02-cache-operator --ignore-not-found >/dev/null
kubectl delete namespace arch-crd-02 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/arch-crd-02
