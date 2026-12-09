#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns work-deploy-01
kubectl -n work-deploy-01 create deployment shop --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n work-deploy-01 rollout status deployment/shop --timeout=120s
