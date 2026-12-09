#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The static host name of w1 is w1.elbe.example" on_node w1 '[ "$(hostnamectl --static)" = w1.elbe.example ] && [ "$(hostname)" = w1.elbe.example ]'
check "elbe-archive.elbe.example resolves to 192.0.2.45 on w1" on_node w1 '[ "$(getent hosts elbe-archive.elbe.example | tr -s "[:space:]" " " | cut -d" " -f1 | head -n 1)" = 192.0.2.45 ]'
check "The connection that w1 uses has the DNS search domain elbe.example and its address settings are unchanged" on_node w1 'B=/root/rhcsa-backup/qa-01; [ -s "$B/uuid" ] && [ -s "$B/ipv4" ] && u="$(cat "$B/uuid")" && nmcli -g ipv4.dns-search connection show "$u" | tr "," "\n" | tr -d " " | grep -qx elbe.example && nmcli -g ipv4.method,ipv4.addresses,ipv4.gateway connection show "$u" | cmp -s - "$B/ipv4"'
check "elbe.example is in the search list that w1 uses now" on_node w1 'grep -E "^search[[:space:]]" /etc/resolv.conf | tr -s "[:space:]" "\n" | grep -qx elbe.example'
