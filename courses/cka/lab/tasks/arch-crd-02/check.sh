#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-crd-02
export F=/opt/cka/arch-crd-02/crd-info.txt

check "crd-info.txt has the kind of the custom resource" bash -c 'tr -d " \r" < "$F" | grep -qx "kind=Cache"'
check "crd-info.txt has the short name" bash -c 'tr -d " \r" < "$F" | grep -qx "shortName=cch"'
check "crd-info.txt has the storage version" bash -c 'tr -d " \r" < "$F" | grep -qx "storageVersion=v1"'
check "crd-info.txt has the operator's ServiceAccount" bash -c 'tr -d " \r" < "$F" | grep -qx "serviceAccount=cache-operator"'
check "Cache sessions exists in arch-crd-02 with engine redis and sizeMi 256" bash -c '[ "$(kubectl -n "$NS" get caches.v1.arch-crd-02.example.com sessions -o jsonpath="{.spec.engine}/{.spec.sizeMi}")" = "redis/256" ]'
