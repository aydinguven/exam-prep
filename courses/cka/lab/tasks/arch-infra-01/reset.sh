#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

on_node w2 '
B=/root/cka-backup/arch-infra-01
swapoff /swap-cka.img 2>/dev/null
sed -i "/swap-cka\.img/d" /etc/fstab
rm -f /swap-cka.img
if [ -d "$B/files" ]; then
  cd "$B/files" && find . -type f | while read -r f; do cp -p "$f" "/${f#./}"; done
  cd /
fi
sysctl -w net.ipv4.ip_forward=1 >/dev/null
rm -rf "$B"
systemctl is-active --quiet kubelet || systemctl restart kubelet
'
