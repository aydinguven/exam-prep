#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export S=/opt/rhcsa/nw-ip-01
export DEV="$(cat "$S/device" 2>/dev/null)"
export CON="$(cat "$S/connection" 2>/dev/null)"

check "The connection holds 10.77.21.10/24 and the address is active" bash -c '[ -n "$CON" ] && nmcli -f ipv4.addresses connection show "$CON" | grep -qF "10.77.21.10/24" && ip -4 -o addr show dev "$DEV" | grep -qF " 10.77.21.10/24 "'
check "The connection holds fd00:77:21::10/64 and the address is active" bash -c '[ -n "$CON" ] && nmcli -f ipv6.addresses connection show "$CON" | grep -qiF "fd00:77:21::10/64" && ip -6 -o addr show dev "$DEV" | grep -qiF " fd00:77:21::10/64 "'
check "The original IPv4 address, default gateway and DNS servers are unchanged" bash -c '[ -s "$S/address" ] && ip -4 -o addr show dev "$DEV" | awk "{ print \$4 }" | grep -qxF "$(cat "$S/address")" && [ "$(ip -4 route show default | head -n 1 | grep -o "via [0-9.]*")" = "$(cat "$S/gateway")" ] && [ "$(grep "^nameserver" /etc/resolv.conf)" = "$(cat "$S/dns")" ] && [ "$(nmcli -g ipv4.method connection show "$CON")" = "$(cat "$S/ipv4-method")" ]'
check "juniper.grove.test and juniper resolve to 10.77.21.50 through /etc/hosts" bash -c 'grep -Eq "^[[:space:]]*10\.77\.21\.50[[:space:]]" /etc/hosts && [ "$(getent hosts juniper.grove.test | awk "{ print \$1 }")" = 10.77.21.50 ] && [ "$(getent hosts juniper | awk "{ print \$1 }")" = 10.77.21.50 ]'
check "The system host name and the entries for cp1, w1 and w2 are unchanged" bash -c '[ -s "$S/hostname" ] && [ "$(hostname)" = "$(cat "$S/hostname")" ] && [ "$(grep -E "(^|[[:space:]])(cp1|w1|w2)([[:space:]]|$)" /etc/hosts)" = "$(cat "$S/hosts")" ]'
