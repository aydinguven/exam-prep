#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
B=/root/cka-backup/xb-01
NODE_READY='[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
NODE_NOT_READY='[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" != "True" ]'

# Undo an earlier run first, so running setup twice is safe.
on_node w2 "if [ -f $B/kubelet.conf ]; then cp -p $B/kubelet.conf /etc/kubernetes/kubelet.conf; systemctl restart kubelet; fi"
wait_for 120 bash -c "$NODE_READY"

# Move ordinary workloads (add-ons included) to the other nodes before w2 goes away,
# so nothing the other exam tasks rely on is stranded on it.
echo "Moving workloads off w2 ..."
kubectl drain w2 --ignore-daemonsets --delete-emptydir-data --force --timeout=120s >/dev/null 2>&1 \
  || echo "WARNING: drain of w2 did not finish cleanly"
for ns in kube-system local-path-storage traefik; do
  kubectl -n "$ns" wait --for=condition=Available deployment --all --timeout=90s >/dev/null 2>&1 || true
done

# Break the kubelet's client configuration: wrong API server port.
on_node w2 "mkdir -p $B && { [ -f $B/kubelet.conf ] || cp -p /etc/kubernetes/kubelet.conf $B/kubelet.conf; } && sed -i -E 's#(server: https://.*):[0-9]+\$#\1:6444#' /etc/kubernetes/kubelet.conf && systemctl restart kubelet"

echo "Waiting for w2 to go NotReady (up to 120s) ..."
wait_for 120 bash -c "$NODE_NOT_READY"
wait_for 30 bash -c 'kubectl get node w2 -o jsonpath="{.spec.taints[*].key}" | grep -Eq "unreachable|not-ready"' || true
kubectl uncordon w2 >/dev/null 2>&1 || true
