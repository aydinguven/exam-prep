#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export DISK="$(spare_disk 1)"
export LV=/dev/vg_danube/lv_danube

check "A swap partition of 512 MiB on the first empty disk is active" bash -c '[ -n "$DISK" ] || exit 1; for d in $(swapon --noheadings --raw --show=NAME); do [ "/dev/$(lsblk -no PKNAME "$d" | head -n 1)" = "$DISK" ] || continue; s="$(lsblk -bdno SIZE "$d")"; [ "$s" -ge 503316480 ] && [ "$s" -le 570425344 ] && exit 0; done; exit 1'
check "/etc/fstab activates that swap partition at boot" bash -c '[ -n "$DISK" ] || exit 1; while read -r spec mp type rest; do [ "$type" = swap ] || continue; case "$spec" in /dev/*) d="$spec" ;; *) d="$(findfs "$spec" 2>/dev/null)" ;; esac; [ -n "$d" ] || continue; d="$(readlink -f "$d")"; [ "/dev/$(lsblk -no PKNAME "$d" | head -n 1)" = "$DISK" ] && [ "$(blkid -o value -s TYPE "$d")" = swap ] && exit 0; done < <(grep -v "^[[:space:]]*#" /etc/fstab); exit 1'
check "Volume group vg_danube sits on a 2 GiB partition of the first empty disk" bash -c '[ -n "$DISK" ] || exit 1; pv="$(pvs --noheadings -o pv_name -S vg_name=vg_danube | tr -d " " | head -n 1)" && [ -n "$pv" ] && [ "/dev/$(lsblk -no PKNAME "$pv" | head -n 1)" = "$DISK" ] && s="$(lsblk -bdno SIZE "$pv")" && [ "$s" -ge 2040109465 ] && [ "$s" -le 2254857830 ]'
check "vg_danube has a physical extent size of 8 MiB" bash -c '[ "$(vgs --noheadings --units m --nosuffix -o vg_extent_size vg_danube | tr -d " " | cut -d. -f1)" = 8 ]'
check "Logical volume lv_danube is 50 extents (400 MiB)" bash -c '[ "$(lvs --noheadings --units m --nosuffix -o lv_size "$LV" | tr -d " " | cut -d. -f1)" = 400 ]'
check "lv_danube holds an ext4 file system mounted at /mnt/danube" bash -c '[ "$(blkid -o value -s TYPE "$LV")" = ext4 ] && [ "$(findmnt -no SOURCE /mnt/danube)" = /dev/mapper/vg_danube-lv_danube ]'
check "/etc/fstab mounts /mnt/danube at boot" bash -c 'findmnt --fstab -no FSTYPE /mnt/danube | grep -qx ext4 && findmnt --fstab -no SOURCE /mnt/danube | grep -q .'
