#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from an empty second disk and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/fs-local-01/reset.sh"

DISK="$(spare_disk 2)"
[ -n "$DISK" ] || { echo "cp1 has no second extra disk. The lab VMs need two 10 GB disks besides the system disk." >&2; exit 1; }

mkdir -p /opt/rhcsa/fs-local-01 /srv/willow

vgcreate -y vg_willow "$DISK" >/dev/null
lvcreate -y -L 600M -n lv_willow vg_willow >/dev/null
mkfs.xfs -q -f /dev/vg_willow/lv_willow

if [ -n "$(tail -c 1 /etc/fstab)" ]; then echo >>/etc/fstab; fi
echo '/dev/mapper/vg_willow-lv_willow /srv/willow xfs defaults,nofail 0 0' >>/etc/fstab
systemctl daemon-reload
mount /srv/willow

# Some data to keep, then fill the file system to about nine tenths.
echo "willow ledger: 18 rods cut, 7 baskets woven" >/srv/willow/ledger.txt
avail="$(df --output=avail -BM /srv/willow | tail -n 1 | tr -dc '0-9')"
fill=$((avail * 92 / 100))
if [ "$fill" -gt 0 ]; then
  fallocate -l "${fill}M" /srv/willow/archive.bin || dd if=/dev/zero of=/srv/willow/archive.bin bs=1M count="$fill" status=none || true
fi
sync
sha256sum /srv/willow/ledger.txt | cut -d' ' -f1 >/opt/rhcsa/fs-local-01/ledger.sha256
blkid -o value -s UUID /dev/vg_willow/lv_willow >/opt/rhcsa/fs-local-01/fs-uuid

echo "Ready. /srv/willow is mounted and nearly full."
