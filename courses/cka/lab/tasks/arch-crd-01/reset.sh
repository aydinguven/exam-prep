#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Deleting the CRD also deletes every Backup object.
kubectl delete crd backups.arch-crd-01.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1
kubectl delete namespace arch-crd-01 --ignore-not-found --wait=false >/dev/null
