#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl delete namespace svc-services-05 --ignore-not-found --wait=false >/dev/null
kubectl delete namespace svc-services-05-db --ignore-not-found --wait=false >/dev/null
