#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Undo, on w1 only: mount, fstab line, logical volume, volume group, and the signatures on
# whatever device was the physical volume. The device names are collected before the group goes.
on_node w1 '
  umount /mnt/chromium >/dev/null 2>&1
  sed -i "\|[[:space:]]/mnt/chromium[[:space:]]|d" /etc/fstab
  devs=$(pvs --noheadings -o pv_name -S vg_name=vg_chromium 2>/dev/null)
  lvremove -f vg_chromium >/dev/null 2>&1
  vgremove -ff -y vg_chromium >/dev/null 2>&1
  for dev in $devs; do
    parent=$(lsblk -no PKNAME "$dev" 2>/dev/null | head -n 1)
    pvremove -ff -y "$dev" >/dev/null 2>&1
    wipefs -a "$dev" >/dev/null 2>&1
    # A physical volume on a partition: clear the partition table of its disk as well.
    if [ -n "$parent" ]; then
      wipefs -a "/dev/$parent" >/dev/null 2>&1
      partprobe "/dev/$parent" >/dev/null 2>&1
    fi
  done
  rmdir /mnt/chromium >/dev/null 2>&1
  systemctl daemon-reload
  udevadm settle >/dev/null 2>&1
  true
' || true
rm -rf "/home/$LAB_USER/rhce/auto-storage-01"
exit 0
