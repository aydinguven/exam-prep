#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from an empty first disk and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/qa-12/reset.sh"

DISK="$(spare_disk 1)"
[ -n "$DISK" ] || { echo "cp1 has no empty extra disk. The lab VMs need two 10 GB disks besides the system disk." >&2; exit 1; }

# mkfs.ext4 is not in the list of prepared packages. No dnf call when it is already there.
command -v mkfs.ext4 >/dev/null 2>&1 || dnf -y -q install e2fsprogs || { sleep 20; dnf -y -q install e2fsprogs; }
echo "Ready. Use the first empty disk."
