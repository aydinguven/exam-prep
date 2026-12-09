#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export AS=--as=system:serviceaccount:xa-01:deployer

check "ServiceAccount deployer exists in xa-01" kubectl -n xa-01 get serviceaccount deployer
check "RoleBinding deployer-binding binds Role deploy-manager to the ServiceAccount" bash -c '[ "$(kubectl -n xa-01 get rolebinding deployer-binding -o jsonpath="{.roleRef.kind}/{.roleRef.name}/{.subjects[?(@.kind==\"ServiceAccount\")].name}")" = "Role/deploy-manager/deployer" ]'
check "deployer can get, list, watch, create, update and patch Deployments but cannot delete them" bash -c 'for v in get list watch create update patch; do kubectl -n xa-01 auth can-i $v deployments.apps $AS || exit 1; done; ! kubectl -n xa-01 auth can-i delete deployments.apps $AS'
check "RoleBinding deployer-view binds ClusterRole view to the ServiceAccount" bash -c '[ "$(kubectl -n xa-01 get rolebinding deployer-view -o jsonpath="{.roleRef.kind}/{.roleRef.name}/{.subjects[?(@.kind==\"ServiceAccount\")].name}")" = "ClusterRole/view/deployer" ]'
check "deployer can list Pods and Services in xa-01 but cannot read Secrets there or list Pods in default" bash -c 'kubectl -n xa-01 auth can-i list pods $AS && kubectl -n xa-01 auth can-i list services $AS && ! kubectl -n xa-01 auth can-i get secrets $AS && ! kubectl -n default auth can-i list pods $AS'
