#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

umount -f /srv/tanzanite 2>/dev/null || true
fstab_drop /srv/tanzanite
fstab_drop vg_peridot
vgremove -ff -y vg_peridot >/dev/null 2>&1 || true
DISK="$(spare_disk 2)"
[ -n "$DISK" ] && wipe_disk "$DISK"
rmdir /srv/tanzanite 2>/dev/null || true
rm -rf /root/rhcsa-backup/disk-lvm-03
exit 0
