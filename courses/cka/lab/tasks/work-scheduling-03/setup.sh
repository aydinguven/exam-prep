#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-scheduling-03

fresh_ns $NS
kubectl -n $NS create quota team-quota --hard=requests.cpu=1,requests.memory=1Gi,limits.cpu=2,limits.memory=2Gi >/dev/null
# Give the quota a moment to become active before any Pod is requested.
wait_for 20 bash -c '[ -n "$(kubectl -n work-scheduling-03 get quota team-quota -o jsonpath="{.status.hard.requests\.cpu}")" ]'
kubectl -n $NS create deployment web --image=nginx:1.27 --replicas=3 >/dev/null
echo "Waiting for the Deployment to fail creating Pods (up to 60s) ..."
wait_for 60 bash -c '[ "$(kubectl -n work-scheduling-03 get deployment web -o jsonpath="{.status.conditions[?(@.type==\"ReplicaFailure\")].status}")" = "True" ]'
