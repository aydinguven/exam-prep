#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export CRD=backups.xa-14.example.com

check "CRD backups.xa-14.example.com exists and is Established" bash -c '[ "$(kubectl get crd $CRD -o jsonpath="{.spec.group}/{.status.conditions[?(@.type==\"Established\")].status}")" = "xa-14.example.com/True" ]'
check "The CRD defines kind Backup, scope Namespaced and short name bkp" bash -c '[ "$(kubectl get crd $CRD -o jsonpath="{.spec.names.kind}/{.spec.names.plural}/{.spec.names.singular}/{.spec.scope}")" = "Backup/backups/backup/Namespaced" ] && kubectl get crd $CRD -o jsonpath="{.spec.names.shortNames[*]}" | tr " " "\n" | grep -qx bkp'
check "Version v1 is served and is the storage version" bash -c '[ "$(kubectl get crd $CRD -o jsonpath="{.spec.versions[?(@.name==\"v1\")].served}/{.spec.versions[?(@.name==\"v1\")].storage}")" = "true/true" ]'
check "The schema types spec.schedule as string and spec.retention as integer" bash -c '[ "$(kubectl get crd $CRD -o jsonpath="{.spec.versions[?(@.name==\"v1\")].schema.openAPIV3Schema.properties.spec.properties.schedule.type}/{.spec.versions[?(@.name==\"v1\")].schema.openAPIV3Schema.properties.spec.properties.retention.type}")" = "string/integer" ]'
check "Backup nightly in xa-14 has schedule 0 2 * * * and retention 7" bash -c '[ "$(kubectl -n xa-14 get backups.v1.xa-14.example.com nightly -o jsonpath="{.spec.schedule}/{.spec.retention}")" = "0 2 * * */7" ]'
