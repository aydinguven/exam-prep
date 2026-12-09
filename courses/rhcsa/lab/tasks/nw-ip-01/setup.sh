#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/nw-ip-01/reset.sh"

S=/opt/rhcsa/nw-ip-01

# The interface with the default route and the connection that is active on it.
DEV="$(ip -4 route show default | awk '{ for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit } }')"
[ -n "$DEV" ] || { echo "cp1 has no IPv4 default route." >&2; exit 1; }
CON="$(nmcli -g GENERAL.CONNECTION device show "$DEV" | head -n 1)"
[ -n "$CON" ] || { echo "No NetworkManager connection is active on $DEV." >&2; exit 1; }

# Record the state the task must not change. Nothing on the network is altered here.
mkdir -p "$S"
printf '%s\n' "$DEV" >"$S/device"
printf '%s\n' "$CON" >"$S/connection"
ip -4 -o addr show dev "$DEV" scope global | awk '{ print $4 }' | head -n 1 >"$S/address"
ip -4 route show default | head -n 1 | grep -o 'via [0-9.]*' >"$S/gateway" || true
grep '^nameserver' /etc/resolv.conf >"$S/dns" || true
hostname >"$S/hostname"
grep -E '(^|[[:space:]])(cp1|w1|w2)([[:space:]]|$)' /etc/hosts >"$S/hosts" || true
nmcli -g ipv4.method connection show "$CON" >"$S/ipv4-method"
nmcli -g ipv6.method connection show "$CON" >"$S/ipv6-method"

echo "Ready. The connection to work on is \"$CON\" on $DEV."
