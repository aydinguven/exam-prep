#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
R="roles/magpie"

check "magpie.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check magpie.yml"
check "roles/magpie has tasks, handlers and defaults with a main.yml each and the template rsyncd.conf.j2" as_user "$P && [ -f $R/tasks/main.yml ] && [ -f $R/handlers/main.yml ] && [ -f $R/defaults/main.yml ] && [ -f $R/templates/rsyncd.conf.j2 ]"
check "The role default of magpie_max_connections is 4" as_user "$P && python3 -c \"import yaml; assert yaml.safe_load(open('$R/defaults/main.yml'))['magpie_max_connections'] == 4\""
check "The handler file of the role names the service rsyncd and a task notifies a handler" as_user "$P && grep -q 'rsyncd' $R/handlers/main.yml && grep -Eq '^ *notify:' $R/tasks/main.yml"
check "magpie.yml applies the role and does not write rsyncd.conf itself" as_user "$P && grep -q 'magpie' magpie.yml && ! grep -q 'rsyncd' magpie.yml"
check "rsync-daemon is installed and rsyncd is running and enabled on w1" on_node w1 "rpm -q rsync-daemon && systemctl is-active rsyncd && systemctl is-enabled rsyncd"
check "/srv/magpie is a directory with mode 0755 on w1" on_node w1 '[ -d /srv/magpie ] && [ "$(stat -c %a /srv/magpie)" = 755 ]'
check "/etc/rsyncd.conf on w1 has the module magpie with the path /srv/magpie and max connections = 6" on_node w1 'f=/etc/rsyncd.conf; grep -qx "\[magpie\]" $f && grep -Eqx "path *= */srv/magpie" $f && grep -Eqx "max connections *= *6" $f'
check "The comment line of the module holds the short host name of w1" on_node w1 'grep -Eqx "comment *= *magpie on $(hostname -s)" /etc/rsyncd.conf'
check "The running rsync daemon on w1 offers the module magpie and w2 has no rsync-daemon" bash -c 'on_node w1 "rsync --contimeout=5 rsync://localhost/ | grep -q ^magpie" && on_node w2 "! rpm -q rsync-daemon"'
