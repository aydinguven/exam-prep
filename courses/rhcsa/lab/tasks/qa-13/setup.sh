#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start from an empty second disk and no trace of an earlier attempt.
bash "$LAB_DIR/tasks/qa-13/reset.sh"

DISK="$(spare_disk 2)"
[ -n "$DISK" ] || { echo "cp1 has no second empty extra disk. The lab VMs need two 10 GB disks besides the system disk." >&2; exit 1; }

vgcreate -y -q vg_nile "$DISK" >/dev/null
lvcreate -y -q -L 1G -n lv_nile vg_nile >/dev/null
udevadm settle 2>/dev/null || true
mkfs.xfs -q -f /dev/vg_nile/lv_nile
mkdir -p /srv/nile /root/rhcsa-backup/qa-13

# /etc/fstab is edited by several exam scripts at the same moment: the lock fstab_drop uses.
(
  flock 9
  echo "/dev/mapper/vg_nile-lv_nile /srv/nile xfs defaults 0 0" >>/etc/fstab
) 9>/run/lock/lab-fstab.lock
systemctl daemon-reload
mount /srv/nile
restorecon -R /srv/nile 2>/dev/null || true

dd if=/dev/urandom of=/srv/nile/ledger.dat bs=1M count=8 status=none
sync
sha256sum /srv/nile/ledger.dat | cut -d" " -f1 >/root/rhcsa-backup/qa-13/ledger.sha256
echo "Ready. vg_nile is on the second empty disk; lv_nile is mounted at /srv/nile."
