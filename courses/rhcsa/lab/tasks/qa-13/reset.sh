#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# /etc/fstab is edited by several exam scripts at the same moment. fstab_drop takes the shared
# lock itself: call it bare.
drop() { fstab_drop "$1" || true; }

umount -f /srv/congo 2>/dev/null || true
umount -f /srv/nile 2>/dev/null || true
drop /srv/congo
drop /srv/nile
drop vg_nile

# A line with a mistyped mount point would survive the wipe and block the next boot:
# drop every line that names something on this disk by path, UUID, PARTUUID or label.
DISK="$(spare_disk 2)"
if [ -n "$DISK" ]; then
  for node in $(lsblk -ln -o PATH "$DISK" 2>/dev/null); do
    swapoff "$node" 2>/dev/null || true
    umount -f "$node" 2>/dev/null || true
    uuid="$(blkid -o value -s UUID "$node" 2>/dev/null || true)"
    partuuid="$(blkid -o value -s PARTUUID "$node" 2>/dev/null || true)"
    label="$(blkid -o value -s LABEL "$node" 2>/dev/null || true)"
    drop "$node"
    if [ -n "$uuid" ]; then drop "$uuid"; fi
    if [ -n "$partuuid" ]; then drop "$partuuid"; fi
    if [ -n "$label" ]; then drop "LABEL=$label"; fi
  done
fi

vgremove -ff -y vg_nile >/dev/null 2>&1 || true
if [ -n "$DISK" ]; then wipe_disk "$DISK" || true; fi
rmdir /srv/congo /srv/nile 2>/dev/null || true
rm -rf /root/rhcsa-backup/qa-13
exit 0
