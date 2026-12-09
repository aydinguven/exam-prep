#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The user writes the CRD. Remove one left from an earlier run first; that also removes its objects.
kubectl delete crd topics.envcrd02.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
fresh_ns env-crd-02
