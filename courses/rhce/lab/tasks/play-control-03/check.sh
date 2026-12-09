#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "fix.yml passes the syntax check" as_user "cd ~/rhce/play-control-03 && ansible-playbook --syntax-check fix.yml"
check "fix.yml still sets barium_mode to active and uses the variable for the file content" as_user "cd ~/rhce/play-control-03 && grep -Eq '^ +barium_mode: *active *$' fix.yml && grep -Eq 'mode=\{\{ *barium_mode *\}\}' fix.yml"
check "/etc/barium is a directory with mode 0755 on both nodes" bash -c "$BOTH" _ '[ -d /etc/barium ] && [ "$(stat -c %a /etc/barium)" = 755 ]'
check "/etc/barium/settings.conf on both nodes holds the line mode=active" bash -c "$BOTH" _ 'grep -qx mode=active /etc/barium/settings.conf'
