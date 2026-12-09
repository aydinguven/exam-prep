#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export LV=/dev/vg_reports/lv_reports

check "Volume group vg_reports exists on one of the empty disks" bash -c 'pv="$(pvs --noheadings -o pv_name -S vg_name=vg_reports | tr -d " " | head -n 1)" && [ -n "$pv" ] && disk="/dev/$(lsblk -no PKNAME "$pv" | head -n 1)" && { [ "$pv" = "$(spare_disk 1)" ] || [ "$pv" = "$(spare_disk 2)" ] || [ "$disk" = "$(spare_disk 1)" ] || [ "$disk" = "$(spare_disk 2)" ]; }'
check "Logical volume lv_reports is 2 GiB" bash -c '[ "$(lvs --noheadings --units m --nosuffix -o lv_size "$LV" | tr -d " " | cut -d. -f1)" = 2048 ]'
check "lv_reports holds an XFS file system" bash -c '[ "$(blkid -o value -s TYPE "$LV")" = xfs ]'
check "/srv/reports is mounted from lv_reports" bash -c '[ "$(findmnt -no SOURCE /srv/reports)" = /dev/mapper/vg_reports-lv_reports ]'
check "/etc/fstab mounts /srv/reports at boot" bash -c 'findmnt --fstab -no FSTYPE /srv/reports | grep -qx xfs && findmnt --fstab -no SOURCE /srv/reports | grep -q . && findmnt --verify >/dev/null 2>&1'
