#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-01
B=/root/cka-backup/$NS
M=/etc/kubernetes/manifests/kube-scheduler.yaml
SCHED_READY='[ "$(kubectl -n kube-system get pod kube-scheduler-cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'

fresh_ns "$NS"

# Back up the manifest while the scheduler is healthy (this also refreshes an old
# backup after a cluster upgrade). If it is already broken, keep the existing backup.
mkdir -p "$B"
if [ -f "$M" ] && { [ ! -f "$B/kube-scheduler.yaml" ] || bash -c "$SCHED_READY" >/dev/null 2>&1; }; then
  cp -p "$M" "$B/kube-scheduler.yaml"
fi
[ -f "$B/kube-scheduler.yaml" ] || { echo "$M not found" >&2; exit 1; }

# Drop the "v" from the image tag (v1.x.y -> 1.x.y): that tag does not exist in the registry.
sed 's#\(image: .*/kube-scheduler\):v#\1:#' "$B/kube-scheduler.yaml" >"$M"
if ! grep -q 'kube-scheduler:[0-9]' "$M"; then
  cp -p "$B/kube-scheduler.yaml" "$M"
  echo "could not change the image in $M" >&2
  exit 1
fi

echo "Waiting for the scheduler to stop (up to 120s) ..."
wait_for 120 bash -c "! $SCHED_READY"

# Created only now, so nothing schedules these Pods.
kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=2 >/dev/null
wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pods --field-selector=status.phase=Pending -o name | wc -l)\" -ge 2 ]"
