#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-rbac-01
export SA=system:serviceaccount:arch-rbac-01:deployer

check "ServiceAccount deployer exists in namespace arch-rbac-01" kubectl -n "$NS" get serviceaccount deployer
check "Role deploy-manager and RoleBinding deployer-binding exist" bash -c 'kubectl -n "$NS" get role deploy-manager && kubectl -n "$NS" get rolebinding deployer-binding'
check "deployer can get, list, watch, create, update and patch Deployments in the namespace" bash -c 'for v in get list watch create update patch; do kubectl auth can-i "$v" deployments.apps -n "$NS" --as="$SA" || exit 1; done'
check "deployer cannot delete Deployments" bash -c '! kubectl auth can-i delete deployments.apps -n "$NS" --as="$SA"'
check "deployer cannot read Pods or Secrets in the namespace" bash -c '! kubectl auth can-i list pods -n "$NS" --as="$SA" && ! kubectl auth can-i get secrets -n "$NS" --as="$SA"'
check "deployer has no rights on Deployments in namespace default" bash -c '! kubectl auth can-i list deployments.apps -n default --as="$SA"'
