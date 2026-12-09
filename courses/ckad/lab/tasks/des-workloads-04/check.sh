#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-workloads-04
D="kubectl -n $NS get deployment thumbnailer -o"
# The Deployment's own Pods: a ReplicaSet adds the pod-template-hash label, the bare Pod has none.
PODS="kubectl -n $NS get pods -l app=thumbnailer,pod-template-hash -o name"

check "Deployment thumbnailer exists with 3 replicas" bash -c "[ \"\$($D jsonpath='{.spec.replicas}')\" = '3' ]"
check "Its Pod template has the labels app=thumbnailer and tier=media" bash -c "[ \"\$($D jsonpath='{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.tier}')\" = 'thumbnailer/media' ]"
check "Its Pods run image nginx:1.27" bash -c "[ \"\$($D jsonpath='{.spec.template.spec.containers[*].image}')\" = 'nginx:1.27' ]"
check "All 3 replicas are ready" wait_for 60 bash -c "[ \"\$($D jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '3/3/3' ]"
check "A Pod of the Deployment has the environment variable QUALITY set to 85" wait_for 30 bash -c "[ \"\$(kubectl -n $NS exec \$($PODS | head -n 1) -- printenv QUALITY)\" = '85' ]"
check "The bare Pod thumbnailer no longer exists" wait_for 15 bash -c "kubectl -n $NS get pod thumbnailer -o name 2>&1 | grep -q NotFound"
