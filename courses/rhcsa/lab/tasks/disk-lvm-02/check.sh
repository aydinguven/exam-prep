#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D1="$(spare_disk 1)"
export D2="$(spare_disk 2)"

check "Volume group vg_birch contains both extra disks" bash -c 'list="$(pvs --noheadings -o pv_name -S vg_name=vg_birch | tr -d " ")"; [ -n "$list" ] && [ -n "$D1" ] && [ -n "$D2" ] || exit 1; for want in "$D1" "$D2"; do ok=0; for pv in $list; do [ "$pv" = "$want" ] && ok=1; [ "/dev/$(lsblk -no PKNAME "$pv" | head -n 1)" = "$want" ] && ok=1; done; [ "$ok" = 1 ] || exit 1; done'
check "vg_birch still uses 8 MiB extents" bash -c '[ "$(vgs --noheadings --units m --nosuffix -o vg_extent_size vg_birch | tr -d " " | cut -d. -f1)" = 8 ]'
check "Logical volume lv_birch_wide is exactly 1500 extents" bash -c '[ "$(lvs --noheadings --units m --nosuffix -o lv_size vg_birch/lv_birch_wide | tr -d " " | cut -d. -f1)" = 12000 ]'
check "Logical volume lv_birch_base still exists with its 50 extents" bash -c '[ "$(lvs --noheadings --units m --nosuffix -o lv_size vg_birch/lv_birch_base | tr -d " " | cut -d. -f1)" = 400 ]'
