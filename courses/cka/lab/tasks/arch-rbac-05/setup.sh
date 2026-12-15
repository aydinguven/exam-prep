#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-rbac-05

fresh_ns $NS
kubectl -n $NS create deployment reporter --image=nginx:1.27 >/dev/null
kubectl -n $NS rollout status deployment/reporter --timeout=120s
