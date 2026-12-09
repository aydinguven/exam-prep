#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/role-roles-01"
R="roles/bismuth"

check "bismuth.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check bismuth.yml"
check "roles/bismuth has tasks, handlers, defaults and meta with a main.yml each and the template bismuth.conf.j2" as_user "$P && [ -f $R/tasks/main.yml ] && [ -f $R/handlers/main.yml ] && [ -f $R/defaults/main.yml ] && [ -f $R/meta/main.yml ] && [ -f $R/templates/bismuth.conf.j2 ]"
check "The role default of bismuth_greeting is hello" as_user "$P && python3 -c \"import yaml; assert yaml.safe_load(open('$R/defaults/main.yml'))['bismuth_greeting'] == 'hello'\""
check "bismuth.yml applies the role and does not write /etc/bismuth.conf itself" as_user "$P && grep -q 'bismuth' bismuth.yml && ! grep -q 'bismuth.conf' bismuth.yml"
check "/etc/bismuth.conf on both nodes has greeting=welcome and a host line with the short host name" bash -c "$BOTH" _ 'grep -qx greeting=welcome /etc/bismuth.conf && grep -qx "host=$(hostname -s)" /etc/bismuth.conf'
check "The handler left /etc/bismuth.stamp with the line reloaded on both nodes" bash -c "$BOTH" _ 'grep -qx reloaded /etc/bismuth.stamp'
