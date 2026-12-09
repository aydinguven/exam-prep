#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "accounts.yml passes the syntax check" as_user "cd ~/rhce/auto-system-02 && ansible-playbook --syntax-check accounts.yml"
check "accounts.yml takes the users from vars/users.yml and does not name them itself" as_user "cd ~/rhce/auto-system-02 && grep -q 'palladium_users' accounts.yml && ! grep -Eq 'osmium|ruthenium' accounts.yml"
check "The group palladium exists on both nodes" bash -c "$BOTH" _ 'getent group palladium'
check "rhodium, osmium and ruthenium exist on both nodes and are members of palladium" bash -c "$BOTH" _ 'for u in rhodium osmium ruthenium; do id -nG $u | grep -qw palladium || exit 1; done'
check "Each of the three users has the comment from the vars file on both nodes" bash -c "$BOTH" _ 'getent passwd rhodium | grep -q ":Rhodium operator:" && getent passwd osmium | grep -q ":Osmium operator:" && getent passwd ruthenium | grep -q ":Ruthenium operator:"'
check "The crontab of rhodium runs /usr/bin/logger palladium report at 02:30 every day on both nodes" bash -c "$BOTH" _ 'crontab -l -u rhodium | grep -Eq "^30 +0?2 +\* +\* +\* +/usr/bin/logger palladium report *$"'
check "The SELinux boolean daemons_dump_core is on now and persistently on both nodes" bash -c "$BOTH" _ 'getsebool daemons_dump_core | grep -q "on$" && semanage boolean -l | grep -Eq "^daemons_dump_core +\(on *, *on\)"'
