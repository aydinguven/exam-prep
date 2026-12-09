#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-04
DIR=/opt/ckad/svc-netpol-04
# Fingerprint of all NetworkPolicies in the namespace. Must be the same command as in setup.sh.
FP="kubectl -n $NS get networkpolicy -o json | jq -cS '[.items[] | {name: .metadata.name, uid: .metadata.uid, spec: .spec}] | sort_by(.name)' | sha256sum | cut -d' ' -f1"

# via <app> <tries> <command>
# Waits for the Deployment's rollout, then runs the command in one of its running Pods that is not
# being deleted (a replaced Pod must not answer for the new ones). Prints OPEN on the first success
# and BLOCKED when every try failed. Nothing is printed when no such Pod exists.
VIA='via() { kubectl -n "$NS" rollout status "deployment/$1" --timeout=30s >/dev/null 2>&1; p=$(kubectl -n "$NS" get pods -l "app=$1" -o json 2>/dev/null | jq -r "[.items[] | select(.metadata.deletionTimestamp == null and .status.phase == \"Running\")] | .[0].metadata.name" 2>/dev/null); kubectl -n "$NS" exec "$p" -- sh -c "for i in $2; do $3 >/dev/null 2>&1 && echo OPEN && exit 0; sleep 1; done; echo BLOCKED" 2>/dev/null; }'

check "The Pod template of Deployment api carries the label the policies select on, and no NetworkPolicy was added, changed or removed" bash -c "[ \"\$(kubectl -n $NS get deployment api -o jsonpath='{.spec.template.metadata.labels.role}')\" = 'backend' ] || exit 1; p=changed; [ \"\$($FP)\" = \"\$(cat $DIR/policies.sha256 2>/dev/null)\" ] && p=unchanged; [ \"\$p\" = 'unchanged' ]"
check "The frontend Pods get an answer from http://api:8080" bash -c "NS=$NS; $VIA; [ \"\$(via frontend '1 2 3' 'wget -q -O /dev/null -T 2 http://api:8080')\" = 'OPEN' ]"
check "The api Pods can connect to db on port 6379 and the frontend Pods still cannot (api/frontend)" bash -c "NS=$NS; $VIA; [ \"\$(via api '1 2 3' 'nc -z -w 2 db 6379')/\$(via frontend 1 'nc -z -w 2 db 6379')\" = 'OPEN/BLOCKED' ]"
