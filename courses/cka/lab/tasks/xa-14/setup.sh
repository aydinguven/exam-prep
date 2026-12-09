#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Deleting the CRD also deletes every Backup object.
kubectl delete crd backups.xa-14.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1
fresh_ns xa-14
