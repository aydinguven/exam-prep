#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

vgremove -ff -y vg_birch >/dev/null 2>&1 || true
for n in 1 2; do
  DISK="$(spare_disk "$n")"
  [ -n "$DISK" ] && wipe_disk "$DISK"
done
exit 0
