#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export B=/root/rhcsa-backup/disk-part-03
export DISK="$(spare_disk 1)"
# The partitions on that disk of 1 GiB and of 2 GiB, give or take 10 MiB.
export P1="$(lsblk -lnb -o PATH,TYPE,SIZE "$DISK" 2>/dev/null | awk '$2 == "part" && $3 >= 1063256064 && $3 <= 1084227584 { print $1; exit }')"
export P2="$(lsblk -lnb -o PATH,TYPE,SIZE "$DISK" 2>/dev/null | awk '$2 == "part" && $3 >= 2136997888 && $3 <= 2157969408 { print $1; exit }')"

check "The disk has a GPT partition table with exactly two partitions" bash -c '[ -n "$DISK" ] && [ "$(blkid -o value -s PTTYPE "$DISK")" = gpt ] && [ "$(lsblk -ln -o TYPE "$DISK" | grep -cx part)" = 2 ]'
check "A partition of 1 GiB holds an ext4 file system with the label amber" bash -c '[ -n "$P1" ] && [ "$(blkid -o value -s TYPE "$P1")" = ext4 ] && [ "$(blkid -o value -s LABEL "$P1")" = amber ]'
check "/srv/amber is mounted from that partition" bash -c '[ -n "$P1" ] && [ "$(findmnt -no SOURCE /srv/amber)" = "$P1" ]'
check "/etc/fstab mounts /srv/amber by label" bash -c '[ "$(findmnt --fstab -no SOURCE /srv/amber | tr -d "\"")" = "LABEL=amber" ] && findmnt --fstab -no FSTYPE /srv/amber | grep -qx ext4'
check "A partition of 2 GiB holds an XFS file system mounted at /srv/citrine" bash -c '[ -n "$P2" ] && [ "$(blkid -o value -s TYPE "$P2")" = xfs ] && [ "$(findmnt -no SOURCE /srv/citrine)" = "$P2" ]'
check "/etc/fstab mounts /srv/citrine by UUID" bash -c '[ -n "$P2" ] && uuid="$(blkid -o value -s UUID "$P2")" && [ -n "$uuid" ] && [ "$(findmnt --fstab -no SOURCE /srv/citrine | tr -d "\"")" = "UUID=$uuid" ] && findmnt --fstab -no FSTYPE /srv/citrine | grep -qx xfs'
check "The leftover partition spinel is gone" bash -c '[ -s "$B/spinel.partuuid" ] && [ -n "$DISK" ] && ! lsblk -ln -o PARTUUID "$DISK" | grep -qix "$(cat "$B/spinel.partuuid")" && ! lsblk -ln -o PARTLABEL "$DISK" | grep -qx spinel'
