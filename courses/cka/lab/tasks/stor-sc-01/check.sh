#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
S="kubectl get storageclass stor-sc-01-fast -o"

check "StorageClass stor-sc-01-fast uses the provisioner rancher.io/local-path" bash -c "[ \"\$($S jsonpath='{.provisioner}')\" = 'rancher.io/local-path' ]"
check "It has volumeBindingMode WaitForFirstConsumer and reclaimPolicy Retain" bash -c "[ \"\$($S jsonpath='{.volumeBindingMode}/{.reclaimPolicy}')\" = 'WaitForFirstConsumer/Retain' ]"
check "It allows volume expansion" bash -c "[ \"\$($S jsonpath='{.allowVolumeExpansion}')\" = 'true' ]"
check "It is marked as the default class" bash -c "[ \"\$($S jsonpath='{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}')\" = 'true' ]"
check "StorageClass stor-sc-01-legacy still exists and exactly one class is marked default" bash -c "kubectl get storageclass stor-sc-01-legacy && [ \"\$(kubectl get storageclass -o jsonpath='{.items[*].metadata.annotations.storageclass\.kubernetes\.io/is-default-class}' | tr ' ' '\n' | grep -cx true)\" = '1' ]"
