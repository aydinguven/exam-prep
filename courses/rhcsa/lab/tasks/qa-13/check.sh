#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export DISK="$(spare_disk 2)"

check "Logical volume lv_nile is 3 GiB" bash -c 's="$(lvs --noheadings --units m --nosuffix -o lv_size /dev/vg_nile/lv_nile | tr -d " " | cut -d. -f1)" && [ -n "$s" ] && [ "$s" -ge 3040 ] && [ "$s" -le 3104 ]'
check "The XFS file system on /srv/nile fills the extended volume and ledger.dat is unchanged" bash -c '[ "$(findmnt -no SOURCE /srv/nile)" = /dev/mapper/vg_nile-lv_nile ] && [ "$(findmnt -no FSTYPE /srv/nile)" = xfs ] && [ "$(findmnt -bno SIZE /srv/nile)" -ge 2900000000 ] && [ -s /root/rhcsa-backup/qa-13/ledger.sha256 ] && [ "$(sha256sum /srv/nile/ledger.dat | cut -d" " -f1)" = "$(cat /root/rhcsa-backup/qa-13/ledger.sha256)" ]'
check "Logical volume lv_congo in vg_nile is 512 MiB" bash -c 's="$(lvs --noheadings --units m --nosuffix -o lv_size /dev/vg_nile/lv_congo | tr -d " " | cut -d. -f1)" && [ -n "$s" ] && [ "$s" -ge 500 ] && [ "$s" -le 524 ]'
check "lv_congo holds a VFAT file system mounted at /srv/congo" bash -c '[ "$(blkid -o value -s TYPE /dev/vg_nile/lv_congo)" = vfat ] && [ "$(findmnt -no SOURCE /srv/congo)" = /dev/mapper/vg_nile-lv_congo ]'
check "/etc/fstab mounts /srv/congo at boot" bash -c 'findmnt --fstab -no FSTYPE /srv/congo | grep -qx vfat && findmnt --fstab -no SOURCE /srv/congo | grep -q .'
