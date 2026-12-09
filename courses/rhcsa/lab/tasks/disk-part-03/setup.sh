#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from an empty first disk and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/disk-part-03/reset.sh"

B=/root/rhcsa-backup/disk-part-03
DISK="$(spare_disk 1)"
[ -n "$DISK" ] || { echo "cp1 has no extra disk. The lab VMs need two 10 GB disks besides the system disk." >&2; exit 1; }

# One leftover partition near the end of the disk, which the user must delete.
parted -s "$DISK" mklabel gpt mkpart spinel ext4 90% 95%
partprobe "$DISK" 2>/dev/null || true
udevadm settle 2>/dev/null || true
PART="$(lsblk -ln -o PATH,TYPE "$DISK" | awk '$2 == "part" { print $1; exit }')"
[ -b "$PART" ] || { echo "The leftover partition did not appear on $DISK." >&2; exit 1; }
mkfs.ext4 -q -F -L spinel "$PART"
udevadm settle 2>/dev/null || true

mkdir -p "$B"
chmod 700 /root/rhcsa-backup "$B"
blkid -o value -s PARTUUID "$PART" >"$B/spinel.partuuid"
[ -s "$B/spinel.partuuid" ] || { echo "The leftover partition has no PARTUUID." >&2; exit 1; }

echo "Ready. The first extra disk has a GPT table and one leftover partition named spinel."
