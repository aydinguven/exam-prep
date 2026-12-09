#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"

check "finch.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check finch.yml"
check "finch.yml applies the role gannet and writes no file itself" as_user "$P && grep -Eq '^ *(- )?(role|name): *gannet|^ *- *gannet *$' finch.yml && ! grep -Eq '(copy|template|lineinfile|blockinfile|shell|command):' finch.yml"
check "/etc/finch-note on w2 holds the single line note=nesting" on_node w2 '[ "$(cat /etc/finch-note)" = note=nesting ]'
check "/etc/finch-note on w2 belongs to root and has mode 0600" on_node w2 '[ "$(stat -c %U:%a /etc/finch-note)" = root:600 ]'
check "The note is on w2 only and no host has the default file /etc/gannet-note" bash -c 'on_node w2 "[ -f /etc/finch-note ] && [ ! -e /etc/gannet-note ]" && for n in cp1 w1; do on_node "$n" "[ ! -e /etc/finch-note ] && [ ! -e /etc/gannet-note ]" || exit 1; done'
