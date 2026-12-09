#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/role-roles-03"

check "timesync.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check timesync.yml"
check "timesync.yml applies the timesync system role" as_user "$P && grep -Eq 'rhel-system-roles\.timesync|rhel_system_roles\.timesync' timesync.yml"
check "/etc/chrony.conf on both nodes has a server line for cp1 with iburst" bash -c "$BOTH" _ 'grep -E "^[[:space:]]*server[[:space:]]+cp1([[:space:]]|$)" /etc/chrony.conf | grep -qw iburst'
check "chronyd is enabled and running on both nodes" bash -c "$BOTH" _ 'systemctl is-enabled -q chronyd && systemctl is-active -q chronyd'
