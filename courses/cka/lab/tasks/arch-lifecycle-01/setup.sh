#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-lifecycle-01
DIR=/opt/cka/arch-lifecycle-01

rm -rf "$DIR"
mkdir -p "$DIR"
chown -R "$LAB_USER": "$DIR"

# A marker with a random value. check.sh looks for this value inside the snapshot
# file, which proves the snapshot was taken after this setup ran.
fresh_ns "$NS"
kubectl -n "$NS" create configmap marker \
  --from-literal=token="cka-marker-$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')" >/dev/null
