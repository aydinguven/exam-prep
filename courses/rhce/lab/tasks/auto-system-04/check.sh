#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/auto-system-04"

check "baseline.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check baseline.yml"
check "baseline.yml compares the memory fact with ginger_min_memory_mb and holds the failure message" as_user "$P && grep -q 'ginger_min_memory_mb' baseline.yml && grep -q 'memtotal_mb' baseline.yml && grep -q 'Not enough memory for the ginger settings' baseline.yml"
check "dos2unix and words are installed on the dev host" on_node w1 "rpm -q dos2unix words"
check "The prod host has neither dos2unix nor words" on_node w2 "! rpm -q dos2unix && ! rpm -q words"
check "The default target is multi-user.target on both nodes" bash -c "$BOTH" _ '[ "$(systemctl get-default)" = multi-user.target ]'
check "net.ipv4.tcp_keepalive_time is 600 on the dev host, now and in /etc/sysctl.d/90-ginger.conf" on_node w1 "[ \"\$(sysctl -n net.ipv4.tcp_keepalive_time)\" = 600 ] && grep -Eq '^net\.ipv4\.tcp_keepalive_time[[:space:]]*=[[:space:]]*600[[:space:]]*\$' /etc/sysctl.d/90-ginger.conf"
check "The prod host has no /etc/sysctl.d/90-ginger.conf and its running value is not 600" on_node w2 "[ ! -e /etc/sysctl.d/90-ginger.conf ] && [ \"\$(sysctl -n net.ipv4.tcp_keepalive_time)\" != 600 ]"
