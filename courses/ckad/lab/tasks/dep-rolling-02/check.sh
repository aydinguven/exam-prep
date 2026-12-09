#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-rolling-02
D="kubectl -n $NS get deploy catalog -o"

check "Container web of Deployment catalog uses image nginx:1.27 again" bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[?(@.name==\"web\")].image}')\" = 'nginx:1.27' ]"
check "All 4 replicas are updated and ready, with no extra Pods" wait_for 60 bash -c "[ \"\$($D jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '4/4/4' ]"
check "No container in the namespace is waiting, so nothing is left in ErrImagePull or ImagePullBackOff" wait_for 30 bash -c "set -o pipefail; [\"\$(kubectl -n $NS get pods -o jsonpath='{.items[*].status.containerStatuses[*].state.waiting.reason}' | wc -w)\" -eq 0 ]"
check "The Deployment was rolled back, not recreated: its revision is higher than 2" bash -c "[ \"\$($D jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}')\" -gt 2 ]"
