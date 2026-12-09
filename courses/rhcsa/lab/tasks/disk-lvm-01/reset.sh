#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

umount -f /srv/reports 2>/dev/null || true
fstab_drop /srv/reports
vgremove -ff -y vg_reports >/dev/null 2>&1 || true
DISK="$(spare_disk 1)"
[ -n "$DISK" ] && wipe_disk "$DISK"
rmdir /srv/reports 2>/dev/null || true
exit 0
