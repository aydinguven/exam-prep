#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/exam-a"

check "curlew.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check curlew.yml"
check "curlew.yml uses a loop, a registered result, a condition and a block with rescue and always" as_user "$P && grep -Eq '^ *(loop|with_items):' curlew.yml && grep -Eq '^ *register:' curlew.yml && grep -Eq '^ *when:' curlew.yml && grep -Eq '^ *(- )?block:' curlew.yml && grep -Eq '^ *rescue:' curlew.yml && grep -Eq '^ *always:' curlew.yml"
check "curlew.yml names neither a host nor one of the groups in a condition" as_user "$P && [ -f curlew.yml ] && ! grep -Eqw 'w1|w2' curlew.yml && ! grep -E '^ *when:' curlew.yml | grep -Eq 'groups|group_names|inventory_hostname'"
check "The directories inbox, outbox and archive exist under /srv/curlew on w1 and w2 with mode 0750" bash -c "$BOTH" _ 'for d in inbox outbox archive; do [ -d /srv/curlew/$d ] && [ "$(stat -c %a /srv/curlew/$d)" = 750 ] || exit 1; done'
check "/etc/curlew-primary on w1 holds the line primary=w1 and w2 has no such file" bash -c 'on_node w1 "grep -qx primary=w1 /etc/curlew-primary" && on_node w2 "[ ! -e /etc/curlew-primary ]"'
check "/etc/curlew.conf on w1 holds the line source=seed" on_node w1 "grep -qx source=seed /etc/curlew.conf"
check "/etc/curlew.conf on w2 holds the line source=fallback" on_node w2 "grep -qx source=fallback /etc/curlew.conf"
check "/etc/curlew-done on w1 and w2 holds the line done" bash -c "$BOTH" _ 'grep -qx done /etc/curlew-done'
