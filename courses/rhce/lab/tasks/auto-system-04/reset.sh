#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Undo, on both nodes: packages, the kernel parameter (file and running value) and the default
# target. The old values were saved by setup.sh; without them the usual defaults are used.
for node in w1 w2; do
  on_node "$node" '
    B=/root/rhce-backup/auto-system-04
    dnf -y -q remove dos2unix words >/dev/null 2>&1
    rm -f /etc/sysctl.d/90-ginger.conf
    old=7200
    [ -s "$B/keepalive" ] && old=$(cat "$B/keepalive")
    sysctl -q -w net.ipv4.tcp_keepalive_time="$old" >/dev/null 2>&1
    target=multi-user.target
    [ -s "$B/target" ] && target=$(cat "$B/target")
    systemctl set-default "$target" >/dev/null 2>&1
    rm -rf "$B"
    true
  ' || true
done
rm -rf "/home/$LAB_USER/rhce/auto-system-04"
exit 0
