#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export DISK="$(spare_disk 1)"
# The partition on that disk whose size is 2 GiB, give or take 10 MiB.
export PART="$(lsblk -lnb -o PATH,TYPE,SIZE "$DISK" 2>/dev/null | awk '$2 == "part" && $3 >= 2136997888 && $3 <= 2157969408 { print $1; exit }')"

check "The first empty disk has a GPT partition table" bash -c '[ -n "$DISK" ] && [ "$(blkid -o value -s PTTYPE "$DISK")" = gpt ]'
check "A partition of 2 GiB exists on that disk" bash -c '[ -n "$PART" ] && [ -b "$PART" ]'
check "The partition holds an ext4 file system" bash -c '[ -n "$PART" ] && [ "$(blkid -o value -s TYPE "$PART")" = ext4 ]'
check "/srv/cedar is mounted from the partition" bash -c '[ -n "$PART" ] && [ "$(findmnt -no SOURCE /srv/cedar)" = "$PART" ]'
check "/etc/fstab mounts /srv/cedar by UUID" bash -c '[ -n "$PART" ] && uuid="$(blkid -o value -s UUID "$PART")" && [ -n "$uuid" ] && [ "$(findmnt --fstab -no SOURCE /srv/cedar | tr -d "\"")" = "UUID=$uuid" ] && findmnt --fstab -no FSTYPE /srv/cedar | grep -qx ext4'
