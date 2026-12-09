#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# A Kubernetes upgrade cannot be undone by a script (kubeadm does not support downgrades).
echo "Nothing to reset. The cluster stays on the version it has now."
echo "To practise the upgrade again, roll cp1, w1 and w2 back to the Proxmox snapshot you took before starting."
