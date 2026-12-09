#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Objects of the base applied without the overlay end up outside the task namespace.
kubectl delete deployments,services -A -l app.kubernetes.io/part-of=mb-08 --ignore-not-found --wait=false >/dev/null 2>&1 || true
kubectl delete namespace mb-08 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/ckad/mb-08
