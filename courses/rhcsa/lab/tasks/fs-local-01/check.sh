#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export LV=/dev/vg_willow/lv_willow
export S=/opt/rhcsa/fs-local-01

check "Logical volume lv_willow is 1500 MiB" bash -c '[ "$(lvs --noheadings --units m --nosuffix -o lv_size "$LV" | tr -d " " | cut -d. -f1)" = 1500 ]'
check "The file system on /srv/willow has grown to fill the logical volume" bash -c 'size="$(findmnt -bno SIZE /srv/willow)" && [ -n "$size" ] && [ "$size" -ge 1363148800 ]'
check "It is still the same XFS file system, mounted from lv_willow" bash -c '[ "$(findmnt -no SOURCE /srv/willow)" = /dev/mapper/vg_willow-lv_willow ] && [ "$(findmnt -no FSTYPE /srv/willow)" = xfs ] && [ -s "$S/fs-uuid" ] && [ "$(blkid -o value -s UUID "$LV")" = "$(cat "$S/fs-uuid")" ]'
check "The existing data is intact" bash -c '[ -f /srv/willow/archive.bin ] && [ "$(sha256sum /srv/willow/ledger.txt | cut -d" " -f1)" = "$(cat "$S/ledger.sha256")" ]'
check "/etc/fstab still mounts /srv/willow at boot" bash -c 'findmnt --fstab -no FSTYPE /srv/willow | grep -qx xfs && findmnt --fstab -no SOURCE /srv/willow | grep -q .'
