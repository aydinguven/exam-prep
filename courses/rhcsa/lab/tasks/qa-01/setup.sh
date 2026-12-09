#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Host name w1, no hosts line and no search domain at the start.
bash "$LAB_DIR/tasks/qa-01/reset.sh"

# Remember which connection w1 uses and its address settings, so that check.sh can see that
# they were left alone. Nothing is changed here.
SAVE='
set -e
B=/root/rhcsa-backup/qa-01
mkdir -p "$B"
dev="$(ip -4 route show default | sed -n "s/.* dev \([^ ]*\).*/\1/p" | head -n 1)"
[ -n "$dev" ]
uuid="$(nmcli -g GENERAL.CON-UUID device show "$dev")"
[ -n "$uuid" ]
echo "$dev" >"$B/device"
echo "$uuid" >"$B/uuid"
nmcli -g ipv4.method,ipv4.addresses,ipv4.gateway connection show "$uuid" >"$B/ipv4"
'
on_node w1 "$SAVE"
echo "Ready. This task is done on w1."
