#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-deploy-01

check "Deployment shop runs image nginx:1.27" bash -c "[ \"\$(kubectl -n $NS get deploy shop -o jsonpath='{.spec.template.spec.containers[0].image}')\" = 'nginx:1.27' ]"
check "Deployment shop has 4 ready replicas" bash -c "[ \"\$(kubectl -n $NS get deploy shop -o jsonpath='{.status.readyReplicas}')\" = '4' ]"
check "Rollout history has at least 3 revisions" bash -c "[ \"\$(kubectl -n $NS get deploy shop -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}')\" -ge 3 ]"
check "A revision carries the change-cause \"upgrade to 1.28\"" bash -c "kubectl -n $NS get rs -o jsonpath='{.items[*].metadata.annotations.kubernetes\.io/change-cause}' | grep -q 'upgrade to 1.28'"
