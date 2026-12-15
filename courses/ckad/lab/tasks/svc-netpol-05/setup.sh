#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-05

fresh_ns $NS
fresh_ns svc-netpol-05-partners
fresh_ns svc-netpol-05-guests
kubectl label namespace svc-netpol-05-partners team=partners --overwrite >/dev/null
kubectl label namespace svc-netpol-05-guests team=guests --overwrite >/dev/null

kubectl -n $NS create deployment api --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n $NS expose deployment api --name=api --port=80 >/dev/null
kubectl -n $NS rollout status deployment/api --timeout=180s
