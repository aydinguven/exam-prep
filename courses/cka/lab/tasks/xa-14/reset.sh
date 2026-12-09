#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete crd backups.xa-14.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1
kubectl delete namespace xa-14 --ignore-not-found --wait=false >/dev/null
