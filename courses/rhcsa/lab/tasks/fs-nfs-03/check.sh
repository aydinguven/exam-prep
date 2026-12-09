#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "autofs is enabled and running" bash -c 'id larimar >/dev/null 2>&1 && systemctl is-enabled -q autofs && systemctl is-active -q autofs'
check "The user larimar can reach the home directory /rhome/larimar and write to it" bash -c 'timeout 30 runuser -l larimar -c "test -r ~/larimar-notes.txt && touch ~/.larimar-probe && rm ~/.larimar-probe"'
check "/rhome/larimar is a read-write NFS mount of w2:/rhome/larimar" bash -c 'timeout 20 stat /rhome/larimar >/dev/null 2>&1; [ "$(findmnt -rn -t nfs,nfs4 -o SOURCE -M /rhome/larimar | head -n 1)" = w2:/rhome/larimar ] && findmnt -rn -t nfs,nfs4 -o OPTIONS -M /rhome/larimar | head -n 1 | tr "," "\n" | grep -qx rw'
check "The mount is made on demand by the automounter" bash -c 'findmnt -rn -t autofs -o TARGET | grep -Eqx "/rhome(/larimar)?"'
check "The share is not in /etc/fstab" bash -c 'id larimar >/dev/null 2>&1 && ! grep -v "^[[:space:]]*#" /etc/fstab | grep -q "/rhome"'
