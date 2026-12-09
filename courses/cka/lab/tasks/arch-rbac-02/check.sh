#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-rbac-02
export SA=system:serviceaccount:arch-rbac-02:monitor

check "monitor can get, list and watch Nodes and PersistentVolumes" bash -c 'for r in nodes persistentvolumes; do for v in get list watch; do kubectl auth can-i "$v" "$r" --as="$SA" || exit 1; done; done'
check "ClusterRoleBinding arch-rbac-02-node-viewer-binding refers to ClusterRole arch-rbac-02-node-viewer" bash -c '[ "$(kubectl get clusterrolebinding arch-rbac-02-node-viewer-binding -o jsonpath="{.roleRef.kind}/{.roleRef.name}")" = "ClusterRole/arch-rbac-02-node-viewer" ]'
check "RoleBinding monitor-view in arch-rbac-02 refers to ClusterRole view" bash -c '[ "$(kubectl -n "$NS" get rolebinding monitor-view -o jsonpath="{.roleRef.kind}/{.roleRef.name}")" = "ClusterRole/view" ]'
check "monitor can list Pods and Deployments in namespace arch-rbac-02" bash -c 'kubectl auth can-i list pods -n "$NS" --as="$SA" && kubectl auth can-i list deployments.apps -n "$NS" --as="$SA"'
check "monitor cannot list Pods in namespace default or kube-system" bash -c '! kubectl auth can-i list pods -n default --as="$SA" && ! kubectl auth can-i list pods -n kube-system --as="$SA"'
check "monitor cannot delete Nodes, create Pods or read Secrets" bash -c '! kubectl auth can-i delete nodes --as="$SA" && ! kubectl auth can-i create pods -n "$NS" --as="$SA" && ! kubectl auth can-i get secrets -n "$NS" --as="$SA"'
