#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

P="cd ~/rhce/auto-storage-03"
DISK="$(awk '/^cardamom_disk:/ { print $2 }' "/home/$LAB_USER/rhce/auto-storage-03/vars/disk.yml" 2>/dev/null)"
PART="$(awk '/^cardamom_part:/ { print $2 }' "/home/$LAB_USER/rhce/auto-storage-03/vars/disk.yml" 2>/dev/null)"
DISK="${DISK:-/dev/none}"
PART="${PART:-/dev/none}"

check "partition.yml passes the syntax check" as_user "$P && ansible-playbook --syntax-check partition.yml"
check "partition.yml uses the variables from vars/disk.yml and names no device itself" as_user "$P && grep -q 'cardamom_disk' partition.yml && ! grep -Eq '/dev/(sd|vd|nvme|xvd|hd)' partition.yml"
check "The disk on w1 has a GPT partition table with exactly one partition" on_node w1 "[ \"\$(lsblk -dn -o PTTYPE $DISK)\" = gpt ] && [ \"\$(lsblk -ln -o TYPE $DISK | grep -c part)\" = 1 ]"
check "Partition 1 is named cardamom and is 1 GiB in size" on_node w1 "[ \"\$(lsblk -dn -o PARTLABEL $PART)\" = cardamom ] && s=\"\$(lsblk -bdn -o SIZE $PART)\" && [ \"\$s\" -ge 1063256064 ] && [ \"\$s\" -le 1084227584 ]"
check "The partition holds an ext4 file system that is mounted on /mnt/cardamom" on_node w1 "[ \"\$(findmnt -no FSTYPE /mnt/cardamom)\" = ext4 ] && [ \"\$(findmnt -no SOURCE /mnt/cardamom)\" = $PART ]"
check "/etc/fstab on w1 mounts /mnt/cardamom as ext4 by the UUID of the partition" on_node w1 "u=\"\$(blkid -s UUID -o value $PART)\" && [ -n \"\$u\" ] && grep -Eq \"^UUID=\$u[[:space:]]+/mnt/cardamom[[:space:]]+ext4[[:space:]]\" /etc/fstab"
check "w2 has no /mnt/cardamom mount and no fstab entry for it" on_node w2 "! findmnt /mnt/cardamom >/dev/null && ! grep -q '/mnt/cardamom' /etc/fstab"
