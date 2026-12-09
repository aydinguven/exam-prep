#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-secrets-02
K="kubectl -n $NS"

check "Pod gateway is Running" wait_for 30 bash -c "[ \"\$($K get pod gateway -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "Pod gateway has a volume from Secret ledger-db" bash -c "[ \"\$($K get pod gateway -o jsonpath='{.spec.volumes[*].secret.secretName}')\" = 'ledger-db' ]"
check "The volume is mounted at /etc/ledger and shows only the files db-pass and db-user" bash -c "[ \"\$($K exec gateway -- ls /etc/ledger | xargs)\" = 'db-pass db-user' ]"
check "File /etc/ledger/db-user holds the value of key username" bash -c "[ \"\$($K exec gateway -- cat /etc/ledger/db-user)\" = 'ledger_app' ]"
check "File /etc/ledger/db-pass holds the value of key password" bash -c "[ \"\$($K exec gateway -- cat /etc/ledger/db-pass)\" = 'T9wq4Zr8' ]"
check "The Secret volume has defaultMode 0400, which the API shows as 256" bash -c "[ \"\$($K get pod gateway -o jsonpath='{.spec.volumes[*].secret.defaultMode}')\" = '256' ]"
