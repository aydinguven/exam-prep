#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-crd-01
export CRD=backups.arch-crd-01.example.com
export BAD_RETENTION='{"apiVersion":"arch-crd-01.example.com/v1","kind":"Backup","metadata":{"name":"cka-check-probe"},"spec":{"schedule":"0 3 * * *","retentionDays":0}}'
export NO_SCHEDULE='{"apiVersion":"arch-crd-01.example.com/v1","kind":"Backup","metadata":{"name":"cka-check-probe"},"spec":{"retentionDays":7}}'
export GOOD='{"apiVersion":"arch-crd-01.example.com/v1","kind":"Backup","metadata":{"name":"cka-check-probe"},"spec":{"schedule":"0 3 * * *","retentionDays":7}}'

check "CRD backups.arch-crd-01.example.com exists and is Established" bash -c '[ "$(kubectl get crd "$CRD" -o jsonpath="{.status.conditions[?(@.type==\"Established\")].status}")" = "True" ]'
check "The CRD defines kind Backup, namespaced, with short name bkp" bash -c '[ "$(kubectl get crd "$CRD" -o jsonpath="{.spec.names.kind}/{.spec.names.plural}/{.spec.names.singular}/{.spec.scope}")" = "Backup/backups/backup/Namespaced" ] && kubectl get crd "$CRD" -o jsonpath="{.spec.names.shortNames[*]}" | tr " " "\n" | grep -qx bkp'
check "Version v1 is served and is the storage version" bash -c '[ "$(kubectl get crd "$CRD" -o jsonpath="{.spec.versions[?(@.name==\"v1\")].served}/{.spec.versions[?(@.name==\"v1\")].storage}")" = "true/true" ]'
check "Backup nightly exists in arch-crd-01 with schedule \"0 2 * * *\" and retentionDays 14" bash -c '[ "$(kubectl -n "$NS" get "backups.arch-crd-01.example.com" nightly -o jsonpath="{.spec.schedule}/{.spec.retentionDays}")" = "0 2 * * */14" ]'
check "The schema rejects a Backup with retentionDays 0" bash -c 'printf "%s" "$GOOD" | kubectl -n "$NS" create --dry-run=server -f - && ! printf "%s" "$BAD_RETENTION" | kubectl -n "$NS" create --dry-run=server -f -'
check "The schema rejects a Backup without a schedule" bash -c 'printf "%s" "$GOOD" | kubectl -n "$NS" create --dry-run=server -f - && ! printf "%s" "$NO_SCHEDULE" | kubectl -n "$NS" create --dry-run=server -f -'
