#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-quotas-02

check "Deployment catalog still wants 4 replicas, and all 4 are updated and ready" wait_for 90 bash -c "[ \"\$(kubectl -n $NS get deploy catalog -o jsonpath='{.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '4/4/4/4' ]"
check "ResourceQuota compute-budget still has the hard limits requests.cpu 500m, requests.memory 256Mi, limits.memory 512Mi and pods 6, and counts 4 Pods with CPU requests" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get resourcequota compute-budget -o jsonpath='{.spec.hard.requests\.cpu}/{.spec.hard.requests\.memory}/{.spec.hard.limits\.memory}/{.spec.hard.pods}/{.status.used.pods}')\" = '500m/256Mi/512Mi/6/4' ] && [ \"\$(kubectl -n $NS get resourcequota compute-budget -o jsonpath='{.status.used.requests\.cpu}')\" != '0' ]"
