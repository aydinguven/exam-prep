#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/nw-ip-02/reset.sh"

# Runs on w1. It only records the state the task must not change, and what reset needs to put
# back. Nothing on the network is altered here.
PROBE="$(cat <<'EOF'
set -e
S=/opt/rhcsa/nw-ip-02
DEV="$(ip -4 route show default | awk '{ for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit } }')"
[ -n "$DEV" ] || { echo "w1 has no IPv4 default route." >&2; exit 1; }
CON="$(nmcli -g GENERAL.CONNECTION device show "$DEV" | head -n 1)"
[ -n "$CON" ] || { echo "No NetworkManager connection is active on $DEV of w1." >&2; exit 1; }
mkdir -p "$S"
chmod a+rx /opt/rhcsa "$S"
printf '%s\n' "$DEV" >"$S/device"
printf '%s\n' "$CON" >"$S/connection"
ip -4 -o addr show dev "$DEV" scope global | awk '{ print $4 }' | head -n 1 >"$S/address"
ip -4 route show default | head -n 1 | grep -o 'via [0-9.]*' >"$S/gateway" || true
nmcli -g ipv4.method connection show "$CON" >"$S/ipv4-method"
nmcli -g ipv4.dns connection show "$CON" >"$S/profile-dns"
nmcli -g ipv4.dns-search connection show "$CON" >"$S/profile-search"
hostnamectl --static >"$S/hostname"
grep -E '(^|[[:space:]])(cp1|w1|w2)([[:space:]]|$)' /etc/hosts >"$S/hosts" || true
echo "The connection to work on is \"$CON\" on $DEV."
EOF
)"
on_node w1 "$PROBE"

echo "Ready. Work on w1."
