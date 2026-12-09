#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The CRD is cluster-scoped; the task id is part of its API group so it cannot collide.
kubectl delete crd backups.arch-crd-01.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1
fresh_ns arch-crd-01
