#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

ALL='for n in cp1 w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/exam-a"

check "falcon-adhoc.sh holds an ad hoc ansible command and does not call ansible-playbook or ansible-navigator" as_user "$P && grep -Eq '(^|[^-a-z])ansible +' falcon-adhoc.sh && ! grep -Eq 'ansible-(playbook|navigator)' falcon-adhoc.sh"
check "/etc/falcon-adhoc on all three hosts holds the line managed by falcon" bash -c "$ALL" _ 'grep -qx "managed by falcon" /etc/falcon-adhoc'
check "/etc/falcon-adhoc on all three hosts belongs to root and has mode 0640" bash -c "$ALL" _ '[ "$(stat -c %U:%a /etc/falcon-adhoc)" = root:640 ]'
check "falcon.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check falcon.yml"
check "/etc/falcon-report.txt on all three hosts has exactly four lines" bash -c "$ALL" _ '[ "$(grep -c "" /etc/falcon-report.txt)" = 4 ]'
check "The HOST line holds the short host name of each host" bash -c "$ALL" _ 'grep -qx "HOST=$(hostname -s)" /etc/falcon-report.txt'
check "The MEMORY_MB line holds the total memory of each host in MiB" bash -c "$ALL" _ 'm=$(grep ^MemTotal: /proc/meminfo | tr -dc 0-9); grep -qx "MEMORY_MB=$((m / 1024))" /etc/falcon-report.txt'
check "The DISK_VDB line holds a size where the host has a disk vdb and NONE where it has none" bash -c "$ALL" _ 'if [ -b /dev/vdb ]; then grep -Eqx "DISK_VDB=[0-9].*" /etc/falcon-report.txt; else grep -qx "DISK_VDB=NONE" /etc/falcon-report.txt; fi'
check "The DISK_SDB line holds a size where the host has a disk sdb and NONE where it has none" bash -c "$ALL" _ 'if [ -b /dev/sdb ]; then grep -Eqx "DISK_SDB=[0-9].*" /etc/falcon-report.txt; else grep -qx "DISK_SDB=NONE" /etc/falcon-report.txt; fi'
