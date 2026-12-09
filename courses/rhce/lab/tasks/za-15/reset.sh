#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Undo: mount, fstab line, logical volume, volume group, and the signatures on whatever device
# was the physical volume. The device names are collected before the group goes; nothing is
# wiped by a device name read from a file, and a machine without vg_petrel loses nothing.
# All three machines, in case the playbook was run against the wrong hosts.
for node in cp1 w1 w2; do
  on_node "$node" '
    findmnt /mnt/petrel >/dev/null 2>&1 && umount /mnt/petrel >/dev/null 2>&1
    grep -q "[[:space:]]/mnt/petrel[[:space:]]" /etc/fstab && sed -i "\|[[:space:]]/mnt/petrel[[:space:]]|d" /etc/fstab
    devs=$(pvs --noheadings -o pv_name -S vg_name=vg_petrel 2>/dev/null)
    lvremove -f vg_petrel >/dev/null 2>&1
    vgremove -ff -y vg_petrel >/dev/null 2>&1
    for dev in $devs; do
      pvremove -ff -y "$dev" >/dev/null 2>&1
      wipefs -a "$dev" >/dev/null 2>&1
    done
    rmdir /mnt/petrel >/dev/null 2>&1
    systemctl daemon-reload
    udevadm settle >/dev/null 2>&1
    true
  ' || true
done
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/petrel.yml" "$DIR/petrel-disk.yml"
exit 0
