#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'
P="cd ~/rhce/auto-storage-04"

check "lvm.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check lvm.yml"
check "lvm.yml holds both messages word for word" as_user "$P && grep -q 'Volume group vg_paprika does not exist' lvm.yml && grep -q 'Could not create 1000 MiB, using 400 MiB' lvm.yml"
check "lvm.yml uses the LVM facts and names no host" as_user "$P && grep -Eq 'lvm' lvm.yml && grep -Eq 'ansible_facts|ansible_lvm' lvm.yml && ! grep -Eqw 'cp1|w1|w2' lvm.yml"
check "lv_paprika on w1 is 1000 MiB in size" on_node w1 "lvs --noheadings --units m --nosuffix -o lv_size vg_paprika/lv_paprika | grep -Eq '^ *1000([.,]0+)? *\$'"
check "lv_paprika on w2 is 400 MiB in size" on_node w2 "lvs --noheadings --units m --nosuffix -o lv_size vg_paprika/lv_paprika | grep -Eq '^ *400([.,]0+)? *\$'"
check "lv_paprika holds an xfs file system and is not mounted on both nodes" bash -c "$BOTH" _ '[ "$(blkid -s TYPE -o value /dev/vg_paprika/lv_paprika)" = xfs ] && ! grep -q "vg_paprika-lv_paprika" /proc/mounts'
check "cp1 has no volume group vg_paprika" bash -c '! vgs vg_paprika >/dev/null 2>&1'
