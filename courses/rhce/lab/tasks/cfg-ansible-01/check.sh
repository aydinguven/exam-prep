#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/cfg-ansible-01"

check "ansible.cfg in the project folder is the configuration file in use" as_user "$P && ansible --version | grep -q 'config file = /home/$LAB_USER/rhce/cfg-ansible-01/ansible.cfg'"
check "The inventory setting points at the file inventory in the project folder" as_user "$P && [ -f inventory ] && ansible-config dump --only-changed | grep -E '^DEFAULT_HOST_LIST\b' | grep -q 'rhce/cfg-ansible-01/inventory'"
check "remote_user is student and forks is 8" as_user "$P && ansible-config dump --only-changed | grep -E '^DEFAULT_REMOTE_USER\b' | grep -qw '$LAB_USER' && ansible-config dump --only-changed | grep -E '^DEFAULT_FORKS\b' | grep -qw 8"
check "Privilege escalation is on by default" as_user "$P && ansible-config dump --only-changed | grep -E '^DEFAULT_BECOME\b' | grep -qw True"
check "The group zinc_app holds only w1 and the group zinc_data holds only w2" as_user "$P && [ \"\$(ansible zinc_app --list-hosts | tail -n +2 | xargs)\" = w1 ] && [ \"\$(ansible zinc_data --list-hosts | tail -n +2 | xargs)\" = w2 ]"
check "The group zinc_site has the child groups zinc_app and zinc_data" as_user "$P && ansible-inventory --graph zinc_site | grep -q '@zinc_app' && ansible-inventory --graph zinc_site | grep -q '@zinc_data'"
check "w2 has the host variable zinc_port with the value 8443 and w1 does not have it" as_user "$P && ansible-inventory --host w2 | grep -Eq 'zinc_port.: .?8443' && ! ansible-inventory --host w1 | grep -q zinc_port"
check "An ad hoc id command reaches both nodes and runs as root" as_user "$P && [ \"\$(ansible all -a id | grep -c 'uid=0(root)')\" = 2 ]"
