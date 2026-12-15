#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-04

fresh_ns $NS
kubectl -n $NS create deployment web --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment web --port=80 >/dev/null
kubectl -n $NS rollout status deployment/web --timeout=180s
