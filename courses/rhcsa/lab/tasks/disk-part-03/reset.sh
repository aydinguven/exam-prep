#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

umount -f /srv/amber 2>/dev/null || true
umount -f /srv/citrine 2>/dev/null || true
fstab_drop /srv/amber
fstab_drop /srv/citrine
fstab_drop LABEL=amber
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
rmdir /srv/amber /srv/citrine 2>/dev/null || true
rm -rf /root/rhcsa-backup/disk-part-03
exit 0
