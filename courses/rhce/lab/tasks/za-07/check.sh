#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "puffin.yml passes the syntax check" as_user "cd ~/rhce/exam-a && ansible-playbook --syntax-check puffin.yml"
check "mtr is installed on w1 and w2" bash -c "$BOTH" _ 'rpm -q mtr'
check "nmap-ncat is installed on w1 and not on w2" bash -c 'on_node w1 "rpm -q nmap-ncat" && on_node w2 "! rpm -q nmap-ncat"'
check "at is installed on w2 and not on w1" bash -c 'on_node w2 "rpm -q at" && on_node w1 "! rpm -q at"'
check "atd is running and enabled on w2" on_node w2 "systemctl is-active atd && systemctl is-enabled atd"
check "The firewall on w2 allows port 17081/tcp now" on_node w2 "firewall-cmd --query-port=17081/tcp"
check "The firewall on w2 allows port 17081/tcp permanently and the firewall on w1 does not allow it" bash -c 'on_node w2 "firewall-cmd --permanent --query-port=17081/tcp" && on_node w1 "! firewall-cmd --query-port=17081/tcp && ! firewall-cmd --permanent --query-port=17081/tcp"'
