#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Deleting the CRD also deletes every object of its kind.
kubectl delete crd deliverywindows.mb10.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
kubectl delete namespace mb-10 --ignore-not-found --wait=false >/dev/null
