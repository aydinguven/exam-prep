#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from an empty first disk and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/disk-part-01/reset.sh"

DISK="$(spare_disk 1)"
[ -n "$DISK" ] || { echo "cp1 has no empty extra disk. The lab VMs need two 10 GB disks besides the system disk." >&2; exit 1; }
echo "Ready. The first empty disk is the one to use."
