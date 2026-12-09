#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Undo, on w1 only: mount, fstab line, and the partition table of the second extra disk if it
# carries this task's partition (named cardamom) or was the device behind /mnt/cardamom.
on_node w1 "$(declare -f spare_disk wipe_disk)"'
  src=$(findmnt -no SOURCE /mnt/cardamom 2>/dev/null)
  parent=""
  [ -n "$src" ] && parent="/dev/$(lsblk -no PKNAME "$src" 2>/dev/null | head -n 1)"
  umount /mnt/cardamom >/dev/null 2>&1
  sed -i "\|[[:space:]]/mnt/cardamom[[:space:]]|d" /etc/fstab
  d=$(spare_disk 2)
  if [ -n "$d" ]; then
    if lsblk -ln -o PARTLABEL "$d" 2>/dev/null | grep -qx cardamom || [ "$parent" = "$d" ]; then
      wipe_disk "$d"
    fi
  fi
  rmdir /mnt/cardamom >/dev/null 2>&1
  systemctl daemon-reload
  true
' || true
rm -rf "/home/$LAB_USER/rhce/auto-storage-03"
exit 0
