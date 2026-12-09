#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-05
B=/root/cka-backup/$NS

fresh_ns "$NS"

# Keep a copy of the DaemonSet for reference (reset.sh repairs the live object).
mkdir -p "$B"
if [ ! -f "$B/kube-proxy-ds.yaml" ]; then
  kubectl -n kube-system get ds kube-proxy -o yaml >"$B/kube-proxy-ds.yaml" || { echo "DaemonSet kube-proxy not found" >&2; exit 1; }
fi

# Point --config at a file that is not in the ConfigMap mount.
kubectl -n kube-system get ds kube-proxy -o yaml \
  | sed 's#--config=/var/lib/kube-proxy/config\.conf#--config=/var/lib/kube-proxy/kube-proxy.conf#' \
  | kubectl replace -f - >/dev/null
if ! kubectl -n kube-system get ds kube-proxy -o jsonpath='{.spec.template.spec.containers[0].command}' | grep -q 'kube-proxy/kube-proxy.conf'; then
  echo "could not change the kube-proxy DaemonSet" >&2
  exit 1
fi

# A rolling update would stop at the first crashing Pod, so replace all of them at once,
# as soon as the DaemonSet controller has seen the new template.
wait_for 30 bash -c 's=$(kubectl -n kube-system get ds kube-proxy -o jsonpath="{.metadata.generation} {.status.observedGeneration}") && set -- $s && [ "$1" = "$2" ]'
kubectl -n kube-system delete pods -l k8s-app=kube-proxy --wait=false >/dev/null
echo "Waiting for kube-proxy to fail on every node (up to 120s) ..."
wait_for 120 bash -c '[ "$(kubectl -n kube-system get ds kube-proxy -o jsonpath="{.status.numberReady}")" = "0" ]'

# Created only now, so no node gets rules for this Service.
kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n "$NS" expose deployment web --port=80 >/dev/null
kubectl -n "$NS" rollout status deployment/web --timeout=180s
