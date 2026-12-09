#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-02
# jq: "<defaultMode of the volume that uses the Secret>/<mounts of that volume at the path in container api>"
export VOLUME='(.spec.template.spec.volumes[]? | select(.secret.secretName == "billing-db")) as $v | "\($v.secret.defaultMode)/\([.spec.template.spec.containers[] | select(.name == "api") | .volumeMounts[]? | select(.name == $v.name and .mountPath == "/etc/billing/db")] | length)"'
# jq: "<Secret name>/<key>" behind the variable DATABASE_PASSWORD of container api
export ENVREF='[.spec.template.spec.containers[] | select(.name == "api") | .env[]? | select(.name == "DATABASE_PASSWORD") | "\(.valueFrom.secretKeyRef.name)/\(.valueFrom.secretKeyRef.key)"] | join(" ")'

check "Secret billing-db holds DB_USER=billing and DB_PASSWORD=p4rcel-7731" bash -c '[ "$(kubectl -n "$NS" get secret billing-db -o jsonpath="{.data.DB_USER}" | base64 -d)/$(kubectl -n "$NS" get secret billing-db -o jsonpath="{.data.DB_PASSWORD}" | base64 -d)" = "billing/p4rcel-7731" ]'
check "Deployment billing-api mounts Secret billing-db at /etc/billing/db in container api with defaultMode 0400" bash -c '[ "$(kubectl -n "$NS" get deployment billing-api -o json | jq -r "$VOLUME")" = "256/1" ]'
check "Container api gets DATABASE_PASSWORD from key DB_PASSWORD of Secret billing-db" bash -c '[ "$(kubectl -n "$NS" get deployment billing-api -o json | jq -r "$ENVREF")" = "billing-db/DB_PASSWORD" ]'
check "Both replicas are updated and ready, and a Pod sees the file DB_USER with mode 400 and the variable" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get deployment billing-api -o jsonpath="{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}")" = "2/2/2" ] && [ "$(kubectl -n "$NS" exec deploy/billing-api -c api -- sh -c "echo \$(cat /etc/billing/db/DB_USER) \$(stat -L -c %a /etc/billing/db/DB_USER) \$DATABASE_PASSWORD")" = "billing 400 p4rcel-7731" ]'
