#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-10
export AS=--as=system:serviceaccount:ma-10:restock-bot

check "ServiceAccount restock-bot exists in ma-10" kubectl -n ma-10 get serviceaccount restock-bot
check "RoleBinding restock-reader-binding binds Role restock-reader to ServiceAccount restock-bot" bash -c '[ "$(kubectl -n "$NS" get rolebinding restock-reader-binding -o jsonpath="{.roleRef.kind}/{.roleRef.name}/{.subjects[?(@.kind==\"ServiceAccount\")].name}")" = "Role/restock-reader/restock-bot" ]'
check "restock-bot can get, list and watch Pods and ConfigMaps but cannot delete them or read Secrets" bash -c 'for r in pods configmaps; do for v in get list watch; do kubectl -n "$NS" auth can-i "$v" "$r" $AS || exit 1; done; done; ! kubectl -n "$NS" auth can-i delete pods $AS && ! kubectl -n "$NS" auth can-i delete configmaps $AS && ! kubectl -n "$NS" auth can-i get secrets $AS'
check "Both replicas of Deployment restock are ready and run under ServiceAccount restock-bot" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get deploy restock -o jsonpath="{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}")" = "2/2/2" ] && [ "$(kubectl -n "$NS" get pods -l app=restock -o jsonpath="{.items[*].spec.serviceAccountName}" | tr " " "\n" | sort -u)" = "restock-bot" ]'
