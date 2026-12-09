#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
BACKUP=/root/cka-backup/net-dns-02

if [ -s "$BACKUP/Corefile" ]; then
  kubectl -n kube-system create configmap coredns --from-file=Corefile="$BACKUP/Corefile" \
    --dry-run=client -o yaml | kubectl -n kube-system apply -f - >/dev/null 2>&1
  kubectl -n kube-system rollout restart deployment/coredns >/dev/null
  kubectl -n kube-system rollout status deployment/coredns --timeout=120s
  rm -rf "$BACKUP"
fi

kubectl delete namespace net-dns-02 --ignore-not-found --wait=false >/dev/null
rm -rf /opt/cka/net-dns-02
