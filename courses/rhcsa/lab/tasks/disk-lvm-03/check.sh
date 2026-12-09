#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export B=/root/rhcsa-backup/disk-lvm-03
export DISK="$(spare_disk 2)"
export P1="$(lsblk -ln -o PATH,TYPE "$DISK" 2>/dev/null | awk '$2 == "part" { print $1 }' | sed -n 1p)"
export P2="$(lsblk -ln -o PATH,TYPE "$DISK" 2>/dev/null | awk '$2 == "part" { print $1 }' | sed -n 2p)"

check "The logical volume lv_tanzanite no longer exists" bash -c 'vgs vg_peridot >/dev/null 2>&1 && ! lvs vg_peridot/lv_tanzanite >/dev/null 2>&1'
check "/srv/tanzanite is not mounted and has no line in /etc/fstab" bash -c '[ -s "$B/iolite.lvuuid" ] && ! findmnt /srv/tanzanite >/dev/null && ! grep -v "^[[:space:]]*#" /etc/fstab | grep -q tanzanite'
check "lv_iolite is the same logical volume as before" bash -c '[ -s "$B/iolite.lvuuid" ] && [ "$(lvs --noheadings -o lv_uuid vg_peridot/lv_iolite | tr -d " ")" = "$(cat "$B/iolite.lvuuid")" ] && ! lvs vg_peridot/lv_tanzanite >/dev/null 2>&1'
check "The data on lv_iolite is unchanged" bash -c '[ -s "$B/ledger.sha256" ] && ! lvs vg_peridot/lv_tanzanite >/dev/null 2>&1 && m="$(mktemp -d)" && mount -o ro /dev/vg_peridot/lv_iolite "$m" && s="$(sha256sum "$m/iolite-ledger.txt" | cut -d" " -f1)"; umount "$m" 2>/dev/null; rmdir "$m" 2>/dev/null; [ -n "$s" ] && [ "$s" = "$(cat "$B/ledger.sha256")" ]'
check "vg_peridot consists of the first partition only" bash -c '[ -n "$P1" ] && [ "$(pvs --noheadings -o pv_name -S vg_name=vg_peridot | tr -d " ")" = "$P1" ]'
check "The second partition still exists and is no longer a physical volume" bash -c '[ -n "$P2" ] && [ -b "$P2" ] && vgs vg_peridot >/dev/null 2>&1 && ! pvs "$P2" >/dev/null 2>&1 && [ "$(blkid -o value -s TYPE "$P2")" != LVM2_member ]'
