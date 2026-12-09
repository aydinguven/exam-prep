#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "control.yml passes the syntax check" as_user "cd ~/rhce/play-control-01 && ansible-playbook --syntax-check control.yml"
check "control.yml takes the directory names from vars/magnesium.yml and does not spell them out" as_user "cd ~/rhce/play-control-01 && grep -q 'magnesium.yml' control.yml && grep -q 'magnesium_dirs' control.yml && ! grep -Eq 'inbox|outbox|archive' control.yml"
check "The directories inbox, outbox and archive exist under /srv/magnesium with mode 0750 on both nodes" bash -c "$BOTH" _ 'for d in inbox outbox archive; do [ -d /srv/magnesium/$d ] && [ "$(stat -c %a /srv/magnesium/$d)" = 750 ] || exit 1; done'
check "/srv/magnesium/PRIMARY on w1 holds the line this node is primary" on_node w1 "grep -qx 'this node is primary' /srv/magnesium/PRIMARY"
check "w2 has the directories but no /srv/magnesium/PRIMARY" on_node w2 "[ -d /srv/magnesium/inbox ] && [ ! -e /srv/magnesium/PRIMARY ]"
