#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

umount -f /srv/willow 2>/dev/null || true
fstab_drop /srv/willow
vgremove -ff -y vg_willow >/dev/null 2>&1 || true
DISK="$(spare_disk 2)"
[ -n "$DISK" ] && wipe_disk "$DISK"
rmdir /srv/willow 2>/dev/null || true
rm -rf /opt/rhcsa/fs-local-01
exit 0
