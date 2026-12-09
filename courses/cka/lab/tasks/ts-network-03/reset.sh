#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-03
BK=/root/cka-backup/$NS

if [ -s "$BK/Corefile" ]; then
  # Put the original Corefile back, whatever the ConfigMap looks like now.
  if kubectl -n kube-system create configmap coredns --from-file=Corefile="$BK/Corefile" --dry-run=client -o yaml \
    | kubectl -n kube-system replace -f - >/dev/null; then
    RESTORED=yes
  fi
else
  # No backup (setup never ran, or reset already ran): only undo the typo if it is there.
  if kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -q 'kubernets cluster\.local'; then
    kubectl -n kube-system get configmap coredns -o yaml \
      | sed 's/kubernets cluster\.local/kubernetes cluster.local/' \
      | kubectl -n kube-system replace -f - >/dev/null
  fi
fi

REPLICAS="$(cat "$BK/replicas" 2>/dev/null)"
case "$REPLICAS" in
  '' | *[!0-9]* | 0) REPLICAS=2 ;;
esac
kubectl -n kube-system scale deployment coredns --replicas="$REPLICAS" >/dev/null
kubectl -n kube-system rollout restart deployment coredns >/dev/null
echo "Waiting for CoreDNS to become Ready (up to 3 minutes) ..."
if kubectl -n kube-system rollout status deployment coredns --timeout=180s >/dev/null; then
  [ "${RESTORED:-no}" = yes ] && rm -rf "$BK"
else
  echo "WARNING: CoreDNS is not Ready. Look at: kubectl -n kube-system logs -l k8s-app=kube-dns" >&2
fi

kubectl delete namespace $NS --ignore-not-found --wait=false >/dev/null
