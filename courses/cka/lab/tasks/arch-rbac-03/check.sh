#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-rbac-03
export SA=system:serviceaccount:arch-rbac-03:reporter

check "reporter can get, list and watch Pods in namespace arch-rbac-03" bash -c 'for v in get list watch; do kubectl auth can-i "$v" pods -n "$NS" --as="$SA" || exit 1; done'
check "RoleBinding reporter-binding refers to Role pod-reader" bash -c '[ "$(kubectl -n "$NS" get rolebinding reporter-binding -o jsonpath="{.roleRef.kind}/{.roleRef.name}")" = "Role/pod-reader" ]'
check "RoleBinding reporter-binding has the ServiceAccount reporter of namespace arch-rbac-03 as subject" bash -c 'kubectl -n "$NS" get rolebinding reporter-binding -o jsonpath="{range .subjects[*]}{.kind}/{.namespace}/{.name}{\"\n\"}{end}" | grep -qx "ServiceAccount/arch-rbac-03/reporter"'
check "Role pod-reader still allows only get, list and watch on pods" bash -c '[ "$(kubectl -n "$NS" get role pod-reader -o jsonpath="{.rules[*].resources[*]}/{.rules[*].verbs[*]}")" = "pods/get list watch" ]'
check "reporter cannot delete Pods or read Secrets" bash -c '! kubectl auth can-i delete pods -n "$NS" --as="$SA" && ! kubectl auth can-i get secrets -n "$NS" --as="$SA"'
