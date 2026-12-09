#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-03
BK=/root/cka-backup/$NS

fresh_ns $NS
kubectl -n $NS create deployment web --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment web --port=80 >/dev/null
kubectl -n $NS rollout status deployment/web --timeout=120s

# Break CoreDNS: misspell the "kubernetes" plugin in the Corefile, then restart
# the Pods. CoreDNS refuses to start with an unknown directive.
CURRENT="$(kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}')"
if [ -z "$CURRENT" ]; then
  echo "ERROR: could not read the Corefile from ConfigMap kube-system/coredns. Nothing was changed." >&2
  exit 1
fi

if printf '%s\n' "$CURRENT" | grep -q 'kubernets cluster\.local'; then
  echo "Corefile is already broken by an earlier setup; keeping the existing backup."
else
  if ! printf '%s\n' "$CURRENT" | grep -q 'kubernetes cluster\.local'; then
    echo "ERROR: the Corefile does not contain the expected line 'kubernetes cluster.local ...'. Nothing was changed." >&2
    exit 1
  fi
  mkdir -p "$BK"
  printf '%s\n' "$CURRENT" >"$BK/Corefile"
  kubectl -n kube-system get deployment coredns -o jsonpath='{.spec.replicas}' >"$BK/replicas"
  TMP="$(mktemp -d)"
  printf '%s\n' "$CURRENT" | sed 's/kubernetes cluster\.local/kubernets cluster.local/' >"$TMP/Corefile"
  kubectl -n kube-system create configmap coredns --from-file=Corefile="$TMP/Corefile" --dry-run=client -o yaml \
    | kubectl -n kube-system replace -f - >/dev/null
  rm -rf "$TMP"
fi

if ! kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -q 'kubernets cluster\.local'; then
  echo "ERROR: the Corefile could not be changed. Run: sudo cka reset $NS" >&2
  exit 1
fi

# Waiting delete, so that only freshly started Pods are counted below.
kubectl -n kube-system delete pod -l k8s-app=kube-dns --wait=true --timeout=90s >/dev/null

echo "Waiting for the fault to show (up to 2 minutes) ..."
if ! wait_for 120 bash -c "kubectl -n kube-system get pods -l k8s-app=kube-dns -o jsonpath='{.items[*].status.containerStatuses[*].restartCount}' | grep -q '[1-9]'"; then
  echo "WARNING: the CoreDNS Pods are not crashing. Look at: kubectl -n kube-system get pods -l k8s-app=kube-dns" >&2
fi
