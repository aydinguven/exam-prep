#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# This setup changes nothing. It only verifies that the cluster is in a state from
# which the upgrade can be practised.
fail() {
  echo "Cannot start the upgrade task: $1" >&2
  exit 1
}

kubectl get --raw /readyz >/dev/null 2>&1 || fail "the API server is not answering."

V="$(kubectl get node cp1 -o jsonpath='{.status.nodeInfo.kubeletVersion}')"
case "$V" in
  v1.36.*) ;;
  v1.37.*) fail "cp1 already runs $V. Roll the VMs back to a Proxmox snapshot taken before the upgrade to practise it again." ;;
  *) fail "cp1 runs an unexpected version: '$V'." ;;
esac

KV="$(kubeadm version -o short 2>/dev/null || true)"
case "$KV" in
  v1.36.*) ;;
  *) fail "kubeadm on cp1 is $KV, a half-finished upgrade. Roll the VMs back to a Proxmox snapshot." ;;
esac

if kubectl get nodes --no-headers | awk '$2 != "Ready" { bad = 1 } END { exit !bad }'; then
  kubectl get nodes
  fail "not every node is Ready and schedulable."
fi

grep -Eq '^[[:space:]]*path: /var/lib/etcd[[:space:]]*$' /etc/kubernetes/manifests/etcd.yaml ||
  fail "etcd does not use /var/lib/etcd. Run 'sudo cka reset arch-lifecycle-02' first."

echo "Preconditions are fine: cp1 runs $V."
echo "Take a Proxmox snapshot of cp1, w1 and w2 NOW. This task has no scripted reset."
