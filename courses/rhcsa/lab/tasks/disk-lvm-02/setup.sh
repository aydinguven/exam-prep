#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from two empty disks and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/disk-lvm-02/reset.sh"

D1="$(spare_disk 1)"
D2="$(spare_disk 2)"
[ -n "$D1" ] && [ -n "$D2" ] || { echo "cp1 needs two 10 GB disks besides the system disk." >&2; exit 1; }

# A volume group with 8 MiB extents on the first disk only, and one small volume in it.
vgcreate -y -s 8M vg_birch "$D1" >/dev/null
lvcreate -y -l 50 -n lv_birch_base vg_birch >/dev/null

echo "Ready. vg_birch is on the first extra disk; the second one is empty."
