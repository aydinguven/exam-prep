#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-15
# jq: every Pod Security label of the namespace as key=value
export PSA='[.metadata.labels | to_entries[] | select(.key | startswith("pod-security.kubernetes.io/")) | "\(.key)=\(.value)"] | sort | join(" ")'
# jq: a Pod built from the Deployment's Pod template, for a server-side dry run
export TOPOD='{apiVersion: "v1", kind: "Pod", metadata: {name: "admission-probe", labels: .spec.template.metadata.labels}, spec: .spec.template.spec}'

check "Namespace mb-15 still enforces only the restricted standard, and a Pod made from the Deployment's template passes admission (server-side dry run)" bash -c '[ "$(kubectl get namespace "$NS" -o json | jq -r "$PSA") $(kubectl -n "$NS" get deployment manifest-sync -o json | jq "$TOPOD" | kubectl -n "$NS" create --dry-run=server -f - -o name 2>/dev/null)" = "pod-security.kubernetes.io/enforce=restricted pod/admission-probe" ]'
check "Deployment manifest-sync has 2 replicas, all updated and ready" wait_for 90 bash -c '[ "$(kubectl -n "$NS" get deployment manifest-sync -o jsonpath="{.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}")" = "2/2/2/2" ]'
check "Container sync still runs busybox:1.36 with its original command, as a user other than root" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get deployment manifest-sync -o jsonpath="{.spec.template.spec.containers[?(@.name==\"sync\")].image}|{.spec.template.spec.containers[?(@.name==\"sync\")].command[*]}")|$(kubectl -n "$NS" exec deploy/manifest-sync -c sync -- sh -c "[ \$(id -u) -ne 0 ] && echo non-root" 2>/dev/null)" = "busybox:1.36|sh -c while true; do date; sleep 30; done|non-root" ]'
