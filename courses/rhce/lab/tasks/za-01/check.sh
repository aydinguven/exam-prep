#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
DUMP="ansible-config dump --only-changed"

check "ansible.cfg in the project directory is the configuration file in use" as_user "$P && ansible --version | grep -q 'config file = /home/$LAB_USER/rhce/exam-a/ansible.cfg'"
check "The inventory setting points at the file inventory in the project directory" as_user "$P && [ -f inventory ] && $DUMP | grep -E '^DEFAULT_HOST_LIST\b' | grep -q 'rhce/exam-a/inventory'"
check "remote_user is student and privilege escalation is on by default" as_user "$P && $DUMP | grep -E '^DEFAULT_REMOTE_USER\b' | grep -qw '$LAB_USER' && $DUMP | grep -E '^DEFAULT_BECOME\b' | grep -qw True"
check "Roles are searched in roles in the project directory and then in /usr/share/ansible/roles" as_user "$P && $DUMP | grep -E '^DEFAULT_ROLES_PATH\b' | grep -q 'rhce/exam-a/roles.*/usr/share/ansible/roles'"
check "Collections are searched in collections in the project directory and then in /usr/share/ansible/collections" as_user "$P && $DUMP | grep -E '^COLLECTIONS_PATHS?\b' | grep -q 'rhce/exam-a/collections.*/usr/share/ansible/collections'"
check "The group dev holds only cp1, test holds only w1 and prod holds only w2" as_user "$P && [ \"\$(ansible dev --list-hosts | tail -n +2 | xargs)\" = cp1 ] && [ \"\$(ansible test --list-hosts | tail -n +2 | xargs)\" = w1 ] && [ \"\$(ansible prod --list-hosts | tail -n +2 | xargs)\" = w2 ]"
check "The group balancers holds only cp1" as_user "$P && [ \"\$(ansible balancers --list-hosts | tail -n +2 | xargs)\" = cp1 ]"
check "The group webservers has the child group prod and holds only w2" as_user "$P && ansible-inventory --graph webservers | grep -q '@prod' && [ \"\$(ansible webservers --list-hosts | tail -n +2 | xargs)\" = w2 ]"
check "cp1 is reached with the local connection" as_user "$P && ansible-inventory --host cp1 | grep -Eq 'ansible_connection.: .?local'"
check "w2 has the variable heron_site with the value exam and neither w1 nor cp1 has it" as_user "$P && ansible-inventory --host w2 | grep -Eq 'heron_site.: .?exam' && ! ansible-inventory --host w1 | grep -q heron_site && ! ansible-inventory --host cp1 | grep -q heron_site"
check "An ad hoc id command runs as root on all three hosts" as_user "$P && [ \"\$(ansible all -a id | grep -c 'uid=0(root)')\" = 3 ]"
