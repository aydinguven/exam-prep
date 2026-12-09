#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/auto-storage-01"
DISK="$(awk '/^lab_disk:/ { print $2 }' "/home/$LAB_USER/rhce/auto-storage-01/vars/disk.yml" 2>/dev/null)"

check "storage.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check storage.yml"
check "storage.yml uses the variable lab_disk and names no disk itself" as_user "$P && grep -q 'lab_disk' storage.yml && ! grep -Eq '/dev/(sd|vd|nvme|xvd|hd)' storage.yml"
check "The volume group vg_chromium on w1 has the disk from vars/disk.yml as its physical volume" on_node w1 "pvs --noheadings -o pv_name -S vg_name=vg_chromium | grep -qw '${DISK:-no-disk-found}'"
check "The logical volume lv_chromium in vg_chromium is 512 MiB in size" on_node w1 "lvs --noheadings --units m --nosuffix -o lv_size vg_chromium/lv_chromium | grep -Eq '^ *512([.,]0+)? *$'"
check "lv_chromium holds an xfs file system that is mounted on /mnt/chromium" on_node w1 "[ \"\$(findmnt -no FSTYPE /mnt/chromium)\" = xfs ] && findmnt -no SOURCE /mnt/chromium | grep -q 'vg_chromium-lv_chromium'"
check "/etc/fstab on w1 has an xfs entry for /mnt/chromium" on_node w1 "grep -Eq '^[^#]+[[:space:]]/mnt/chromium[[:space:]]+xfs[[:space:]]' /etc/fstab"
check "w2 has no volume group vg_chromium and no /mnt/chromium mount" on_node w2 "! vgs vg_chromium >/dev/null 2>&1 && ! findmnt /mnt/chromium >/dev/null"
