#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

umount -f /srv/maple 2>/dev/null || true
fstab_drop /srv/maple

DISK="$(spare_disk 2)"
if [ -n "$DISK" ]; then
  # Remove every /etc/fstab line that points at this disk, however the user wrote it.
  for p in $(lsblk -ln -o PATH "$DISK"); do
    swapoff "$p" 2>/dev/null || true
    for tag in UUID PARTUUID; do
      v="$(blkid -o value -s "$tag" "$p" 2>/dev/null)"
      [ -n "$v" ] && fstab_drop "$v"
    done
    for tag in LABEL PARTLABEL; do
      v="$(blkid -o value -s "$tag" "$p" 2>/dev/null)"
      if [ -n "$v" ]; then
        fstab_drop "$tag=$v"
        fstab_drop "$tag=\"$v\""
      fi
    done
    [ "$p" != "$DISK" ] && fstab_drop "$p"
  done
  wipe_disk "$DISK"
fi

rmdir /srv/maple 2>/dev/null || true
rm -rf /opt/rhcsa/disk-part-02
exit 0
