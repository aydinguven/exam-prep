#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-rolling-04
D="kubectl -n $NS get deploy notifier -o"
C="{.spec.template.spec.containers[?(@.name==\"app\")]"
# setup.sh wrote the revision the task started from (2). One rollout means exactly one more.
START="$(tr -cd '0-9' </opt/ckad/dep-rolling-04/.start-revision 2>/dev/null)"
WANT=$(( ${START:-2} + 1 ))

check "Container app of Deployment notifier uses image nginx:1.28" bash -c "[ \"\$($D jsonpath='$C.image}')\" = 'nginx:1.28' ]"
check "Container app requests cpu 100m and memory 64Mi" bash -c "[ \"\$($D jsonpath='$C.resources.requests.cpu}/$C.resources.requests.memory}')\" = '100m/64Mi' ]"
check "Deployment notifier is not paused and all 3 replicas run the new template and are ready" wait_for 60 bash -c "[ \"\$($D jsonpath='{.spec.paused}/$C.image}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}' | sed 's/^false//')\" = '/nginx:1.28/3/3/3' ]"
check "Both changes went out as one rollout: the revision is exactly one higher than before" bash -c "[ \"\$($D jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}')\" = '$WANT' ]"
