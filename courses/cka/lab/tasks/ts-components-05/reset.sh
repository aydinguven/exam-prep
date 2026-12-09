#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-05

kubectl -n kube-system get ds kube-proxy -o yaml \
  | sed 's#--config=/var/lib/kube-proxy/kube-proxy\.conf#--config=/var/lib/kube-proxy/config.conf#' \
  | kubectl replace -f - >/dev/null

echo "Waiting for kube-proxy (up to 180s) ..."
kubectl -n kube-system rollout status ds/kube-proxy --timeout=180s
kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null
rm -rf "/root/cka-backup/$NS"
