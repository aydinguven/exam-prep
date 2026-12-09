#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The namespace (and with it the PVC) must be gone before the retained PV can be deleted.
kubectl delete namespace xb-06 --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1

for pv in $(kubectl get pv -o jsonpath='{range .items[?(@.spec.storageClassName=="xb-06-fast")]}{.metadata.name}{"\n"}{end}' 2>/dev/null); do
  path="$(kubectl get pv "$pv" -o jsonpath='{.spec.hostPath.path}{.spec.local.path}' 2>/dev/null)"
  node="$(kubectl get pv "$pv" -o jsonpath='{.spec.nodeAffinity.required.nodeSelectorTerms[0].matchExpressions[0].values[0]}' 2>/dev/null)"
  kubectl delete pv "$pv" --wait=false >/dev/null 2>&1
  case "$path" in
    /opt/local-path-provisioner/pvc-*) on_node "${node:-w1}" "rm -rf '$path'" >/dev/null 2>&1 ;;
  esac
done
kubectl delete storageclass xb-06-fast --ignore-not-found >/dev/null 2>&1
exit 0
