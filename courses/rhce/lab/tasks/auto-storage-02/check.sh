#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "files.yml passes the syntax check" as_user "cd ~/rhce/auto-storage-02 && ansible-playbook --syntax-check files.yml"
check "manganese.conf on both nodes has mode=production as its only mode line" bash -c "$BOTH" _ 'f=/etc/manganese/manganese.conf; [ "$(grep -c "^mode=" $f)" = 1 ] && grep -qx mode=production $f'
check "No debug is left in the file and both level lines read info on both nodes" bash -c "$BOTH" _ 'f=/etc/manganese/manganese.conf; ! grep -q debug $f && grep -qx log_level=info $f && grep -qx audit_level=info $f'
check "max_clients=50 and timeout=30 stand between the default block markers on both nodes" bash -c "$BOTH" _ 'b=$(sed -n "/^# BEGIN ANSIBLE MANAGED BLOCK/,/^# END ANSIBLE MANAGED BLOCK/p" /etc/manganese/manganese.conf); echo "$b" | grep -qx max_clients=50 && echo "$b" | grep -qx timeout=30'
check "The lines listen=127.0.0.1 and the first comment line are still there on both nodes" bash -c "$BOTH" _ 'f=/etc/manganese/manganese.conf; grep -qx listen=127.0.0.1 $f && head -n 1 $f | grep -qx "# manganese service settings"'
check "/var/tmp/manganese-conf.tar.gz on both nodes is a gzip tar archive that contains manganese.conf" bash -c "$BOTH" _ 'tar -tzf /var/tmp/manganese-conf.tar.gz | grep -q "manganese\.conf$"'
check "fetched/w1.tar.gz and fetched/w2.tar.gz on cp1 hold the edited manganese.conf" as_user "cd ~/rhce/auto-storage-02 && for h in w1 w2; do tar -xzOf fetched/\$h.tar.gz | grep -qx mode=production || exit 1; done"
