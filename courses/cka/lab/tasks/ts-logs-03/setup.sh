#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-logs-03
OUT=/opt/cka/$NS

fresh_ns $NS

mkdir -p "$OUT"
rm -f "$OUT/failed-image.txt"
chown -R "$LAB_USER": "$OUT"

# Tag 1.277 does not exist in the nginx repository (typo for 1.27).
kubectl -n $NS create deployment web --image=nginx:1.277 --replicas=3 >/dev/null

echo "Waiting for the fault to show (up to 2 minutes) ..."
if ! wait_for 120 bash -c "kubectl -n $NS get pods -l app=web -o jsonpath='{.items[*].status.containerStatuses[*].state.waiting.reason}' | grep -Eq 'ImagePullBackOff|ErrImagePull'"; then
  echo "WARNING: the Pods did not reach ImagePullBackOff. Look at: kubectl -n $NS get pods" >&2
fi
