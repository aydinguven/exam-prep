#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/cont-templates-02"
F="/etc/clove-hosts"
# The address a host uses for its default route: what Ansible reports as default_ipv4.address.
Q='ip -4 route get 8.8.8.8 2>/dev/null | sed -n "s/.* src \([0-9.]*\).*/\1/p" | head -n 1'
IP_CP1="$(on_node cp1 "$Q" 2>/dev/null)"
IP_W1="$(on_node w1 "$Q" 2>/dev/null)"
IP_W2="$(on_node w2 "$Q" 2>/dev/null)"

check "clove.yml passes the syntax check and templates/clove-hosts.j2 exists" as_user "$P && [ -f templates/clove-hosts.j2 ] && ansible-playbook --syntax-check clove.yml"
check "Neither clove.yml nor the template contains the name of a lab host" as_user "$P && [ -f clove.yml ] && ! grep -Eqw 'cp1|w1|w2' clove.yml templates/clove-hosts.j2"
check "/etc/clove-hosts on the dev host starts with the two localhost lines" on_node w1 "[ \"\$(sed -n 1p $F)\" = '127.0.0.1 localhost localhost.localdomain' ] && [ \"\$(sed -n 2p $F)\" = '::1 localhost localhost.localdomain' ]"
check "The file has a line for w1 with its default IPv4 address, a full name and the short name" on_node w1 "grep -Eq '^${IP_W1:-none}[[:space:]]+[^[:space:]]+[[:space:]]+w1\$' $F"
check "The file has a line for w2 with its default IPv4 address, a full name and the short name" on_node w1 "grep -Eq '^${IP_W2:-none}[[:space:]]+[^[:space:]]+[[:space:]]+w2\$' $F"
check "The file has a line for cp1 with its default IPv4 address, a full name and the short name" on_node w1 "grep -Eq '^${IP_CP1:-none}[[:space:]]+[^[:space:]]+[[:space:]]+cp1\$' $F"
check "The file has exactly five lines and none of them is empty" on_node w1 "[ \"\$(wc -l <$F)\" = 5 ] && ! grep -q '^[[:space:]]*\$' $F"
check "The file is owned by root and has mode 0644" on_node w1 "[ \"\$(stat -c '%U %a' $F)\" = 'root 644' ]"
check "The hosts in test and prod have no /etc/clove-hosts" bash -c 'on_node w2 "[ ! -e /etc/clove-hosts ]" && [ ! -e /etc/clove-hosts ]'
