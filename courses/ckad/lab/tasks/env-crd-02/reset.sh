#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Deleting the CRD also deletes every Topic.
kubectl delete crd topics.envcrd02.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
kubectl delete namespace env-crd-02 --ignore-not-found --wait=false >/dev/null
