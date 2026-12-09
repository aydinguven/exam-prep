#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
PORT='semanage port -l | grep -E "^http_port_t +tcp " | grep -qw 17085'

check "tern.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check tern.yml"
check "tern.yml uses the SELinux system role" as_user "$P && grep -Eq 'rhel-system-roles\.selinux|redhat\.rhel_system_roles\.selinux' tern.yml"
check "TCP port 17085 has the SELinux type http_port_t on w2" on_node w2 "$PORT"
check "The boolean tftp_home_dir is on in the running policy on w2" on_node w2 'getsebool tftp_home_dir | grep -q "on$"'
check "The boolean tftp_home_dir is on persistently on w2" on_node w2 'semanage boolean -l | grep -Eq "^tftp_home_dir +\(on *, *on\)"'
check "SELinux is enforcing on w2 and w1 has neither the port label nor the boolean" bash -c 'on_node w2 "[ \"\$(getenforce)\" = Enforcing ] && $0" && on_node w1 "! { $0; } && getsebool tftp_home_dir | grep -q \"off\$\""' "$PORT"
