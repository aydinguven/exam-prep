#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-secrets-02

fresh_ns $NS

# Three keys: the task asks for two of them as files, under other names.
kubectl -n $NS create secret generic ledger-db \
  --from-literal=username=ledger_app \
  --from-literal=password=T9wq4Zr8 \
  --from-literal=admin-password=Root5ecret >/dev/null
