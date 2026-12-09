#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Deployment portal runs nginx:1.28 with 4 ready and up-to-date replicas" bash -c '[ "$(kubectl -n xa-04 get deploy portal -o jsonpath="{.spec.template.spec.containers[0].image}/{.spec.replicas}/{.status.readyReplicas}/{.status.updatedReplicas}")" = "nginx:1.28/4/4/4" ]'
check "Update strategy is RollingUpdate with maxUnavailable 0 and maxSurge 2" bash -c '[ "$(kubectl -n xa-04 get deploy portal -o jsonpath="{.spec.strategy.type}/{.spec.strategy.rollingUpdate.maxUnavailable}/{.spec.strategy.rollingUpdate.maxSurge}")" = "RollingUpdate/0/2" ]'
check "The Deployment went through a rollback and a new rollout (revision 4 or higher)" bash -c '[ "$(kubectl -n xa-04 get deploy portal -o jsonpath="{.metadata.annotations.deployment\.kubernetes\.io/revision}")" -ge 4 ]'
