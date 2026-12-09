#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Undo, on both nodes: the logical volume, the volume group that setup made, and the partition
# table of the disk it was on. The device names are collected before the group goes.
for node in w1 w2; do
  on_node "$node" '
    umount /dev/vg_paprika/lv_paprika >/dev/null 2>&1
    sed -i "/vg_paprika/d" /etc/fstab
    devs=$(pvs --noheadings -o pv_name -S vg_name=vg_paprika 2>/dev/null)
    lvremove -f vg_paprika >/dev/null 2>&1
    vgremove -ff -y vg_paprika >/dev/null 2>&1
    for dev in $devs; do
      parent=$(lsblk -no PKNAME "$dev" 2>/dev/null | head -n 1)
      pvremove -ff -y "$dev" >/dev/null 2>&1
      wipefs -a "$dev" >/dev/null 2>&1
      if [ -n "$parent" ]; then
        wipefs -a "/dev/$parent" >/dev/null 2>&1
        partprobe "/dev/$parent" >/dev/null 2>&1
      fi
    done
    systemctl daemon-reload
    udevadm settle >/dev/null 2>&1
    true
  ' || true
done
rm -rf "/home/$LAB_USER/rhce/auto-storage-04"
exit 0
