#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=env-crd-02
export CRD=topics.envcrd02.example.com
# Probe objects for the two schema checks. They are only sent with --dry-run=server, so nothing is stored.
export VALID='{"apiVersion":"envcrd02.example.com/v1","kind":"Topic","metadata":{"name":"ckad-check-probe"},"spec":{"owner":"probe","partitions":3}}'
export NO_OWNER='{"apiVersion":"envcrd02.example.com/v1","kind":"Topic","metadata":{"name":"ckad-check-probe"},"spec":{"partitions":3}}'
export ZERO_PARTITIONS='{"apiVersion":"envcrd02.example.com/v1","kind":"Topic","metadata":{"name":"ckad-check-probe"},"spec":{"owner":"probe","partitions":0}}'

check "CRD topics.envcrd02.example.com exists and is Established" bash -c "[ \"\$(kubectl get crd $CRD -o jsonpath='{.status.conditions[?(@.type==\"Established\")].status}')\" = 'True' ]"
check "It defines kind Topic with plural topics and short name tp, namespaced" bash -c "kubectl get crd $CRD -o jsonpath='{.spec.names.shortNames[*]}' | tr ' ' '\n' | grep -qx tp && [ \"\$(kubectl get crd $CRD -o jsonpath='{.spec.names.kind}/{.spec.names.plural}/{.spec.scope}')\" = 'Topic/topics/Namespaced' ]"
check "Its only version is v1, served and used for storage" bash -c "[ \"\$(kubectl get crd $CRD -o jsonpath='{.spec.versions[*].name}/{.spec.versions[?(@.name==\"v1\")].served}/{.spec.versions[?(@.name==\"v1\")].storage}')\" = 'v1/true/true' ]"
check "The schema types spec.owner as string and spec.partitions as integer" bash -c "[ \"\$(kubectl get crd $CRD -o jsonpath='{.spec.versions[?(@.name==\"v1\")].schema.openAPIV3Schema.properties.spec.properties.owner.type}/{.spec.versions[?(@.name==\"v1\")].schema.openAPIV3Schema.properties.spec.properties.partitions.type}')\" = 'string/integer' ]"
check "Printer column Partitions shows .spec.partitions as an integer" bash -c "[ \"\$(kubectl get crd $CRD -o jsonpath='{.spec.versions[?(@.name==\"v1\")].additionalPrinterColumns[?(@.name==\"Partitions\")].type}/{.spec.versions[?(@.name==\"v1\")].additionalPrinterColumns[?(@.name==\"Partitions\")].jsonPath}')\" = 'integer/.spec.partitions' ]"
check "Topic orders-events exists in env-crd-02 with owner team-checkout and partitions 6" bash -c "[ \"\$(kubectl -n $NS get $CRD orders-events -o jsonpath='{.spec.owner}/{.spec.partitions}')\" = 'team-checkout/6' ]"
check "The API server accepts a valid Topic and rejects one without an owner" bash -c 'printf "%s" "$VALID" | kubectl -n "$NS" create --dry-run=server -f - && ! printf "%s" "$NO_OWNER" | kubectl -n "$NS" create --dry-run=server -f -'
check "The API server accepts a valid Topic and rejects one with partitions 0" bash -c 'printf "%s" "$VALID" | kubectl -n "$NS" create --dry-run=server -f - && ! printf "%s" "$ZERO_PARTITIONS" | kubectl -n "$NS" create --dry-run=server -f -'
