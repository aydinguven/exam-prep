#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-rbac-05
export SA=system:serviceaccount:arch-rbac-05:pod-lister
export DEF=system:serviceaccount:arch-rbac-05:default

check "ServiceAccount pod-lister exists in namespace arch-rbac-05" kubectl -n "$NS" get serviceaccount pod-lister
check "Role pod-list and RoleBinding pod-lister-binding exist" bash -c 'kubectl -n "$NS" get role pod-list && kubectl -n "$NS" get rolebinding pod-lister-binding'
check "pod-lister can get and list Pods in the namespace" bash -c 'for v in get list; do kubectl auth can-i "$v" pods -n "$NS" --as="$SA" || exit 1; done'
check "pod-lister cannot delete Pods and cannot read Secrets" bash -c '! kubectl auth can-i delete pods -n "$NS" --as="$SA" && ! kubectl auth can-i get secrets -n "$NS" --as="$SA"'
check "The default ServiceAccount cannot list Pods" bash -c '! kubectl auth can-i list pods -n "$NS" --as="$DEF"'
check "The Pod template of Deployment reporter names the ServiceAccount pod-lister" bash -c '[ "$(kubectl -n "$NS" get deployment reporter -o jsonpath="{.spec.template.spec.serviceAccountName}")" = "pod-lister" ]'
check "Every running Pod of Deployment reporter runs as pod-lister" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get pods -l app=reporter -o jsonpath="{.items[*].spec.serviceAccountName}" | tr " " "\n" | sort -u)" = "pod-lister" ]'
