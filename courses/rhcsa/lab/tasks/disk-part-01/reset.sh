#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

umount -f /srv/cedar 2>/dev/null || true
fstab_drop /srv/cedar
DISK="$(spare_disk 1)"
if [ -n "$DISK" ]; then
  # Remove every /etc/fstab line that points at this disk, also one with a mistyped mount point.
  for p in $(lsblk -ln -o PATH "$DISK"); do
    for tag in UUID PARTUUID; do
      v="$(blkid -o value -s "$tag" "$p" 2>/dev/null)"
      [ -n "$v" ] && fstab_drop "$v"
    done
    [ "$p" != "$DISK" ] && fstab_drop "$p"
  done
  wipe_disk "$DISK"
fi
rmdir /srv/cedar 2>/dev/null || true
exit 0
