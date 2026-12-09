#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# /etc/fstab is edited by several exam scripts at the same moment. fstab_drop takes the shared
# lock itself: call it bare.
drop() { fstab_drop "$1" || true; }

DISK="$(spare_disk 1)"
umount -f /mnt/danube 2>/dev/null || true
drop /mnt/danube
drop vg_danube

# The swap line can name the partition by path, UUID, PARTUUID or label: drop them all.
if [ -n "$DISK" ]; then
  for node in $(lsblk -ln -o PATH "$DISK" 2>/dev/null); do
    swapoff "$node" 2>/dev/null || true
    uuid="$(blkid -o value -s UUID "$node" 2>/dev/null || true)"
    partuuid="$(blkid -o value -s PARTUUID "$node" 2>/dev/null || true)"
    label="$(blkid -o value -s LABEL "$node" 2>/dev/null || true)"
    drop "$node"
    if [ -n "$uuid" ]; then drop "$uuid"; fi
    if [ -n "$partuuid" ]; then drop "$partuuid"; fi
    if [ -n "$label" ]; then drop "LABEL=$label"; fi
  done
fi

vgremove -ff -y vg_danube >/dev/null 2>&1 || true
if [ -n "$DISK" ]; then wipe_disk "$DISK" || true; fi
rmdir /mnt/danube 2>/dev/null || true
exit 0
