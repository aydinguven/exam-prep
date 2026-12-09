#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xb-06

# Remove what an earlier attempt left behind (the class uses reclaim policy Retain).
for pv in $(kubectl get pv -o jsonpath='{range .items[?(@.spec.storageClassName=="xb-06-fast")]}{.metadata.name}{"\n"}{end}' 2>/dev/null || true); do
  path="$(kubectl get pv "$pv" -o jsonpath='{.spec.hostPath.path}{.spec.local.path}' 2>/dev/null || true)"
  node="$(kubectl get pv "$pv" -o jsonpath='{.spec.nodeAffinity.required.nodeSelectorTerms[0].matchExpressions[0].values[0]}' 2>/dev/null || true)"
  kubectl delete pv "$pv" --ignore-not-found --wait=false >/dev/null 2>&1 || true
  case "$path" in
    /opt/local-path-provisioner/pvc-*) on_node "${node:-w1}" "rm -rf '$path'" >/dev/null 2>&1 || true ;;
  esac
done
kubectl delete storageclass xb-06-fast --ignore-not-found >/dev/null 2>&1
