#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Deleting the CRD also deletes every object of its kind.
kubectl delete crd featureflags.envcrd01.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
kubectl delete namespace env-crd-01 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/env-crd-01
