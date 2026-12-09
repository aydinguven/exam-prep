#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=stor-pvc-03

# Order matters: Pods first, then the claim (with the namespace), then the volume, then the data.
kubectl -n $NS delete pod --all --force --grace-period=0 >/dev/null 2>&1 || true
kubectl delete namespace $NS --ignore-not-found --wait=true --timeout=90s >/dev/null 2>&1 || true
kubectl delete pv stor-pvc-03-pv --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
for n in cp1 w1 w2; do
  on_node "$n" "rm -rf /srv/cka/stor-pvc-03" || true
done
rm -rf /root/cka-backup/$NS
