#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from an empty second disk and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/disk-part-02/reset.sh"

DISK="$(spare_disk 2)"
[ -n "$DISK" ] || { echo "cp1 has no second extra disk. The lab VMs need two 10 GB disks besides the system disk." >&2; exit 1; }

mkdir -p /opt/rhcsa/disk-part-02 /srv/maple

# One 1 GiB data partition that the user must leave alone.
parted -s "$DISK" mklabel gpt mkpart maple_data ext4 1MiB 1025MiB
partprobe "$DISK" 2>/dev/null || true
udevadm settle 2>/dev/null || true
PART="$(lsblk -ln -o PATH,TYPE "$DISK" | awk '$2 == "part" { print $1; exit }')"
[ -b "$PART" ] || { echo "The data partition did not appear on $DISK." >&2; exit 1; }
mkfs.ext4 -q -F -L maple_data "$PART"
mount "$PART" /srv/maple
echo "maple stock list: 40 planks, 12 beams, 3 burls" >/srv/maple/stock.txt
sync
sha256sum /srv/maple/stock.txt | cut -d' ' -f1 >/opt/rhcsa/disk-part-02/stock.sha256

echo "Ready. The second extra disk has one partition, mounted at /srv/maple."
