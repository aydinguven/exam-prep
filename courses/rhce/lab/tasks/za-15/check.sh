#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/exam-a"
DISK="$(awk '/^petrel_disk:/ { print $2 }' "/home/$LAB_USER/rhce/exam-a/petrel-disk.yml" 2>/dev/null)"

check "petrel.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check petrel.yml"
check "petrel.yml uses the variable petrel_disk and names no disk itself" as_user "$P && grep -q 'petrel_disk' petrel.yml && ! grep -Eq '/dev/(sd|vd|nvme|xvd|hd)' petrel.yml"
check "petrel.yml asks for 12 GiB and carries the fallback message" as_user "$P && grep -Eiq '12 *g|12288' petrel.yml && grep -q 'petrel: volume group too small, using 800 MiB' petrel.yml"
check "The volume group vg_petrel on w2 has the disk from petrel-disk.yml as its physical volume" on_node w2 "pvs --noheadings -o pv_name -S vg_name=vg_petrel | grep -qw '${DISK:-no-disk-found}'"
check "The logical volume lv_petrel in vg_petrel is 800 MiB in size" on_node w2 "lvs --noheadings --units m --nosuffix -o lv_size vg_petrel/lv_petrel | grep -Eq '^ *800([.,]0+)? *$'"
check "lv_petrel holds an xfs file system that is mounted on /mnt/petrel" on_node w2 "[ \"\$(findmnt -no FSTYPE /mnt/petrel)\" = xfs ] && findmnt -no SOURCE /mnt/petrel | grep -q 'vg_petrel-lv_petrel'"
check "/etc/fstab on w2 has an xfs entry for /mnt/petrel" on_node w2 "grep -Eq '^[^#]+[[:space:]]/mnt/petrel[[:space:]]+xfs[[:space:]]' /etc/fstab"
check "w2 has the volume group vg_petrel and neither cp1 nor w1 has it" bash -c 'on_node w2 "vgs vg_petrel" && for n in cp1 w1; do on_node "$n" "! vgs vg_petrel >/dev/null 2>&1 && ! findmnt /mnt/petrel >/dev/null" || exit 1; done'
