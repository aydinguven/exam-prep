#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-03

check "Deployment checkout uses RollingUpdate with maxSurge 2 and maxUnavailable 1" bash -c '[ "$(kubectl -n "$NS" get deploy checkout -o jsonpath="{.spec.strategy.type}/{.spec.strategy.rollingUpdate.maxSurge}/{.spec.strategy.rollingUpdate.maxUnavailable}")" = "RollingUpdate/2/1" ]'
check "Image nginx:1.28 was rolled out and its ReplicaSet is scaled to 0 again" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get rs -l app=checkout --no-headers -o "custom-columns=IMAGE:.spec.template.spec.containers[0].image,REPLICAS:.spec.replicas" | grep "^nginx:1\.28 " | tr -s " " | cut -d" " -f2)" = "0" ]'
check "Deployment checkout is at revision 3 or higher" bash -c '[ "$(kubectl -n "$NS" get deploy checkout -o jsonpath="{.metadata.annotations.deployment\.kubernetes\.io/revision}")" -ge 3 ]'
check "After the rollback all 4 replicas run nginx:1.27 and are ready" wait_for 90 bash -c '[ "$(kubectl -n "$NS" get deploy checkout -o jsonpath="{.metadata.annotations.deployment\.kubernetes\.io/revision}")" -ge 3 ] && [ "$(kubectl -n "$NS" get deploy checkout -o jsonpath="{.spec.template.spec.containers[0].image}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}")" = "nginx:1.27/4/4/4" ]'
