#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-rbac-04
DIR=/opt/cka/arch-rbac-04

kubectl delete certificatesigningrequest arch-rbac-04-jane --ignore-not-found >/dev/null
fresh_ns "$NS"

rm -rf "$DIR"
mkdir -p "$DIR"
openssl genrsa -out "$DIR/jane.key" 2048 2>/dev/null
openssl req -new -key "$DIR/jane.key" -out "$DIR/jane.csr" -subj "/CN=jane"
chown -R "$LAB_USER": "$DIR"

kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n "$NS" rollout status deployment/web --timeout=120s
