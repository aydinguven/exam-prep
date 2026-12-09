#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
F=/opt/cka/arch-kubeadm-01/join.sh

# Remove the bootstrap token the user created, if the file still names one.
TOKEN="$(grep -oE '[a-z0-9]{6}\.[a-z0-9]{16}' "$F" 2>/dev/null | head -1)"
if [ -n "$TOKEN" ]; then
  kubeadm token delete "$TOKEN" >/dev/null 2>&1
fi
rm -rf /opt/cka/arch-kubeadm-01
