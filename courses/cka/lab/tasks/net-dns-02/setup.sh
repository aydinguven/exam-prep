#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-dns-02
OUT=/opt/cka/net-dns-02
BACKUP=/root/cka-backup/net-dns-02

mkdir -p "$BACKUP"
if [ -s "$BACKUP/Corefile" ]; then
  # A backup from an earlier run exists: start again from the original Corefile.
  kubectl -n kube-system create configmap coredns --from-file=Corefile="$BACKUP/Corefile" \
    --dry-run=client -o yaml | kubectl -n kube-system apply -f - >/dev/null 2>&1
  kubectl -n kube-system rollout restart deployment/coredns >/dev/null
else
  kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' >"$BACKUP/Corefile"
fi
kubectl -n kube-system rollout status deployment/coredns --timeout=120s

fresh_ns "$NS"
kubectl -n "$NS" create deployment db --image=nginx:1.27 >/dev/null
kubectl -n "$NS" expose deployment db --name=db --port=80 >/dev/null
kubectl -n "$NS" rollout status deployment/db --timeout=120s

mkdir -p "$OUT"
rm -f "$OUT/coredns-backup.yaml"
chown -R "$LAB_USER" "$OUT"
