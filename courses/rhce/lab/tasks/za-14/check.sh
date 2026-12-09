#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
# Runs on cp1: for every host, a line "<address> <name that contains the short name> <short name>".
HOSTLINES='for n in cp1 w1 w2; do ip=$(on_node "$n" "ip -4 route get 8.8.8.8 | grep -oE \"src [0-9.]+\" | cut -c5-" | head -n 1); short=$(on_node "$n" "hostname -s"); [ -n "$ip" ] && [ -n "$short" ] || exit 1; grep -Eq "^${ip} [^[:space:]]*${short}[^[:space:]]* ${short}\$" /etc/egret-hosts || exit 1; done'

check "egret.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check egret.yml"
check "templates/egret-hosts.j2 has a loop and both templates name no host" as_user "$P && grep -Eq '\{%-? *for ' templates/egret-hosts.j2 && [ -f templates/egret-env.j2 ] && ! grep -Eqw 'cp1|w1|w2' templates/egret-hosts.j2 templates/egret-env.j2"
check "/etc/egret-hosts on cp1 has exactly three lines" on_node cp1 '[ "$(grep -c "" /etc/egret-hosts)" = 3 ]'
check "/etc/egret-hosts on cp1 has a line with the address, a fully qualified name and the short name of each of cp1, w1 and w2" bash -c "$HOSTLINES"
check "/etc/egret-hosts is on cp1 and neither on w1 nor on w2" bash -c 'on_node cp1 "[ -f /etc/egret-hosts ]" && on_node w1 "[ ! -e /etc/egret-hosts ]" && on_node w2 "[ ! -e /etc/egret-hosts ]"'
check "/etc/egret-env on cp1 holds the single line Development" on_node cp1 '[ "$(cat /etc/egret-env)" = Development ]'
check "/etc/egret-env on w1 holds the single line Test" on_node w1 '[ "$(cat /etc/egret-env)" = Test ]'
check "/etc/egret-env on w2 holds the single line Production" on_node w2 '[ "$(cat /etc/egret-env)" = Production ]'
