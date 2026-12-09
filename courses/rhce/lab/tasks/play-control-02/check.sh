#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "resilient.yml passes the syntax check" as_user "cd ~/rhce/play-control-02 && ansible-playbook --syntax-check resilient.yml"
check "aluminium-clean has run on both nodes" bash -c "$BOTH" _ '[ -e /var/lib/aluminium/cleaned ]'
check "/etc/aluminium-status on w1 holds the line status=ok" on_node w1 "grep -qx status=ok /etc/aluminium-status"
check "/etc/aluminium-status on w2 holds the line status=degraded" on_node w2 "grep -qx status=degraded /etc/aluminium-status"
check "/etc/aluminium-done on both nodes holds the line finished" bash -c "$BOTH" _ 'grep -qx finished /etc/aluminium-done'
