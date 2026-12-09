#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-03
# Short-lived client Pod: exits 0 only if both names resolve and answer. Always cleaned up.
PROBE="kubectl -n $NS delete pod check-client --ignore-not-found --wait=true --timeout=30s; timeout 90 kubectl -n $NS run check-client --rm -i --restart=Never --quiet --image=busybox:1.36 -- sh -c 'wget -q -O /dev/null -T 5 http://web && wget -q -O /dev/null -T 5 http://web.ts-network-03.svc.cluster.local' </dev/null; rc=\$?; kubectl -n $NS delete pod check-client --ignore-not-found --wait=false; exit \$rc"

check "Every CoreDNS replica is Ready" wait_for 40 bash -c 'r="$(kubectl -n kube-system get deploy coredns -o jsonpath="{.status.readyReplicas}")"; s="$(kubectl -n kube-system get deploy coredns -o jsonpath="{.spec.replicas}")"; [ -n "$r" ] && [ "$r" -ge 1 ] && [ "$r" = "$s" ]'
check "The Corefile in ConfigMap coredns uses the kubernetes plugin for cluster.local" bash -c "kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}' | grep -Eq '^[[:space:]]*kubernetes[[:space:]]+cluster\.local'"
check "A client Pod in ts-network-03 reaches Service web by its short name and by its full DNS name" bash -c "$PROBE"
