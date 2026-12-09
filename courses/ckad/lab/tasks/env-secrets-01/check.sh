#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-secrets-01
K="kubectl -n $NS"
VAR=".spec.containers[*].env[?(@.name==\"SMTP_PASSWORD\")].valueFrom.secretKeyRef"

check "Secret mail-credentials is of type Opaque" bash -c "[ \"\$($K get secret mail-credentials -o jsonpath='{.type}')\" = 'Opaque' ]"
check "Secret mail-credentials holds the username notifier" bash -c "[ \"\$($K get secret mail-credentials -o jsonpath='{.data.username}' | base64 -d)\" = 'notifier' ]"
check "Secret mail-credentials holds the password Xk7pLm2q9, 9 characters with no newline at the end" bash -c "[ \"\$($K get secret mail-credentials -o jsonpath='{.data.password}' | base64 -d)\" = 'Xk7pLm2q9' ] && [ \"\$($K get secret mail-credentials -o jsonpath='{.data.password}' | base64 -d | wc -c)\" -eq 9 ]"
check "Pod mailer is Running" wait_for 30 bash -c "[ \"\$($K get pod mailer -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "The container of Pod mailer has SMTP_PASSWORD=Xk7pLm2q9" bash -c "[ \"\$($K exec mailer -- printenv SMTP_PASSWORD)\" = 'Xk7pLm2q9' ]"
check "SMTP_PASSWORD is read from key password of Secret mail-credentials" bash -c "[ \"\$($K get pod mailer -o jsonpath='{$VAR.name}/{$VAR.key}')\" = 'mail-credentials/password' ]"
