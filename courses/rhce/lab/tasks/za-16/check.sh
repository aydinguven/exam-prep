#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/exam-a"

check "dunlin.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check dunlin.yml"
check "The crontab of dunlin on w1 and w2 runs /usr/bin/logger dunlin sync every 10 minutes" bash -c "$BOTH" _ 'crontab -l -u dunlin | grep -Eqx "\*/10 +\* +\* +\* +\* +/usr/bin/logger dunlin sync"'
check "The cron entry carries the name dunlin sync and is the only job of dunlin" bash -c "$BOTH" _ 'crontab -l -u dunlin | grep -qx "#Ansible: dunlin sync" && [ "$(crontab -l -u dunlin | grep -Evc "^ *(#|$)")" = 1 ]'
check "/srv/dunlin/dunlin-data.tar.gz on w1 and w2 is a gzip-compressed tar archive that holds host.txt" bash -c "$BOTH" _ 'gzip -t /srv/dunlin/dunlin-data.tar.gz && tar -tzf /srv/dunlin/dunlin-data.tar.gz | grep -q "host.txt$"'
check "dunlin-fetched/dunlin-w1.tar.gz in the project directory holds the data of w1" as_user "$P && tar -xzOf dunlin-fetched/dunlin-w1.tar.gz --wildcards '*host.txt' | grep -qx node=w1"
check "dunlin-fetched/dunlin-w2.tar.gz in the project directory holds the data of w2" as_user "$P && tar -xzOf dunlin-fetched/dunlin-w2.tar.gz --wildcards '*host.txt' | grep -qx node=w2"
