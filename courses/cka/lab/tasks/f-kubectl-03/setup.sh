#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=f-kubectl-03
DIR=/opt/cka/f-kubectl-03

fresh_ns "$NS"
rm -rf "$DIR"
mkdir -p "$DIR"
chown -R "$LAB_USER": "$DIR"

# Created in a non-alphabetical order, two seconds apart, so that sorting by age differs from sorting by name.
kubectl -n "$NS" run delta --image=registry.k8s.io/pause:3.10 --labels=app=delta >/dev/null
sleep 2
kubectl -n "$NS" run alpha --image=busybox:1.36 --labels=app=alpha --command -- sleep 86400 >/dev/null
sleep 2
kubectl -n "$NS" run charlie --image=nginx:1.27 --labels=app=charlie >/dev/null
sleep 2
kubectl -n "$NS" run bravo --image=registry.k8s.io/pause:3.10 --labels=app=bravo >/dev/null

kubectl -n "$NS" wait --for=condition=Ready pod --all --timeout=180s
