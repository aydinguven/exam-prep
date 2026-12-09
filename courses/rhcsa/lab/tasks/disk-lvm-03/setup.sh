#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from an empty second disk and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/disk-lvm-03/reset.sh"

B=/root/rhcsa-backup/disk-lvm-03
DISK="$(spare_disk 2)"
[ -n "$DISK" ] || { echo "cp1 has no second extra disk. The lab VMs need two 10 GB disks besides the system disk." >&2; exit 1; }

# Two partitions, both physical volumes of one volume group.
parted -s "$DISK" mklabel gpt mkpart peridot_a ext4 1MiB 4097MiB mkpart peridot_b ext4 4097MiB 6145MiB
partprobe "$DISK" 2>/dev/null || true
udevadm settle 2>/dev/null || true
P1="$(lsblk -ln -o PATH,TYPE "$DISK" | awk '$2 == "part" { print $1 }' | sed -n 1p)"
P2="$(lsblk -ln -o PATH,TYPE "$DISK" | awk '$2 == "part" { print $1 }' | sed -n 2p)"
[ -b "$P1" ] && [ -b "$P2" ] || { echo "The two partitions did not appear on $DISK." >&2; exit 1; }

# Both volumes are created while the group has only the first partition, so the second
# physical volume, added afterwards, is certain to be empty.
vgcreate -y vg_peridot "$P1" >/dev/null
lvcreate -y -L 1G -n lv_iolite vg_peridot >/dev/null
lvcreate -y -L 1G -n lv_tanzanite vg_peridot >/dev/null
vgextend -y vg_peridot "$P2" >/dev/null
mkfs.xfs -q -f /dev/vg_peridot/lv_iolite
mkfs.xfs -q -f /dev/vg_peridot/lv_tanzanite

mkdir -p "$B" /srv/tanzanite
chmod 700 /root/rhcsa-backup "$B"

# The volume that stays: one file on it, not mounted.
M="$(mktemp -d)"
mount /dev/vg_peridot/lv_iolite "$M"
echo "iolite ledger: 14 crates received, 9 shipped, 5 in store" >"$M/iolite-ledger.txt"
sync
sha256sum "$M/iolite-ledger.txt" | cut -d' ' -f1 >"$B/ledger.sha256"
umount "$M"
rmdir "$M"
lvs --noheadings -o lv_uuid vg_peridot/lv_iolite | tr -d ' ' >"$B/iolite.lvuuid"

# The volume that goes: mounted, with a line in /etc/fstab. nofail keeps the machine bootable
# if the disk is wiped by something else before this task is reset.
(
  flock 9
  printf '%s\n' '/dev/mapper/vg_peridot-lv_tanzanite /srv/tanzanite xfs defaults,nofail 0 0' >>/etc/fstab
) 9>/run/lock/lab-fstab.lock
systemctl daemon-reload
mount /srv/tanzanite
echo "tanzanite scratch data, no longer needed" >/srv/tanzanite/tanzanite-scratch.txt

echo "Ready. vg_peridot is on the two partitions of the second extra disk; lv_tanzanite is mounted at /srv/tanzanite."
