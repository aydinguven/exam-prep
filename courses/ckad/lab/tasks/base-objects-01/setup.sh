#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=base-objects-01
IMG=registry.k8s.io/pause:3.10

fresh_ns $NS

# Bare Pods, so that nothing recreates them or puts their labels back.
kubectl -n $NS run api-1 --image=$IMG --labels=app=api,env=staging >/dev/null
kubectl -n $NS run api-2 --image=$IMG --labels=app=api,env=staging,canary=true >/dev/null
kubectl -n $NS run api-3 --image=$IMG --labels=app=api,env=prod >/dev/null
kubectl -n $NS run worker-1 --image=$IMG --labels=app=worker,env=staging >/dev/null
kubectl -n $NS run worker-2 --image=$IMG --labels=app=worker,env=prod,canary=true >/dev/null
kubectl -n $NS run db-1 --image=$IMG --labels=app=db,env=prod >/dev/null

kubectl -n $NS wait --for=condition=Ready pod --all --timeout=180s
