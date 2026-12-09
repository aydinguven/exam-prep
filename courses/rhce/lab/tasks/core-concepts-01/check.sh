#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "/etc/copper-adhoc on both nodes holds the line made ad hoc and has mode 0600" bash -c "$BOTH" _ 'grep -qx "made ad hoc" /etc/copper-adhoc && [ "$(stat -c %a /etc/copper-adhoc)" = 600 ]'
check "report.yml passes the syntax check" as_user "cd ~/rhce/core-concepts-01 && ansible-playbook --syntax-check report.yml"
check "The report on w1 has host=w1, family=RedHat and line=smelter-1" on_node w1 "grep -qx host=w1 /etc/copper-report.txt && grep -qx family=RedHat /etc/copper-report.txt && grep -qx line=smelter-1 /etc/copper-report.txt"
check "The report on w2 has host=w2, family=RedHat and line=smelter-2" on_node w2 "grep -qx host=w2 /etc/copper-report.txt && grep -qx family=RedHat /etc/copper-report.txt && grep -qx line=smelter-2 /etc/copper-report.txt"
check "The kernel line of each report matches the running kernel of that node" bash -c "$BOTH" _ 'grep -qx "kernel=$(uname -r)" /etc/copper-report.txt'
check "answer.txt names the lineinfile parameter insertbefore" as_user "cd ~/rhce/core-concepts-01 && grep -qx 'insertbefore' answer.txt"
