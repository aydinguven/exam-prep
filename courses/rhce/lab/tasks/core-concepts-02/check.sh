#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/core-concepts-02"

check "hwreport.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check hwreport.yml"
check "hwreport.yml reads the custom fact through ansible_local and has two plays" as_user "$P && grep -q 'ansible_local' hwreport.yml && [ \"\$(grep -Ec '^[[:space:]]*-?[[:space:]]*hosts:' hwreport.yml)\" -ge 2 ]"
check "The report on both nodes keeps the comment line and names the host" bash -c "$BOTH" _ 'grep -qx "# Hardware report" /root/fennel-report.txt && grep -qx "HOST=$(hostname -s)" /root/fennel-report.txt'
check "MEMORY_MB is the total memory of each node in MB" bash -c "$BOTH" _ 'grep -qx "MEMORY_MB=$(awk "/^MemTotal:/ { print int(\$2 / 1024) }" /proc/meminfo)" /root/fennel-report.txt'
check "BIOS is the BIOS version of each node" bash -c "$BOTH" _ 'b="$(cat /sys/class/dmi/id/bios_version 2>/dev/null)"; grep -qxF "BIOS=${b:-NA}" /root/fennel-report.txt'
check "DISK_ONE_SIZE is a size in GB and DISK_TWO_SIZE is NONE on both nodes" bash -c "$BOTH" _ 'grep -Eqx "DISK_ONE_SIZE=[0-9]+([.][0-9]+)? ?GB" /root/fennel-report.txt && grep -qx "DISK_TWO_SIZE=NONE" /root/fennel-report.txt'
check "/etc/ansible/facts.d/fennel.fact on both nodes has the section garden with the key plot" bash -c "$BOTH" _ 'grep -qx "\[garden\]" /etc/ansible/facts.d/fennel.fact && grep -qx "plot=bed-$(hostname -s)" /etc/ansible/facts.d/fennel.fact'
check "PLOT in the report is the value of the custom fact on both nodes" bash -c "$BOTH" _ 'grep -qx "PLOT=bed-$(hostname -s)" /root/fennel-report.txt'
check "No placeholder is left and the report still has seven lines on both nodes" bash -c "$BOTH" _ '[ "$(wc -l </root/fennel-report.txt)" = 7 ] && ! grep -Eq "inventoryhostname|memory_in_MB|BIOS_version|disk_one_size|disk_two_size|custom_fact" /root/fennel-report.txt'
