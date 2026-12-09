#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export DISK="$(spare_disk 2)"
# The swap partition on that disk whose size is 512 MiB, give or take 12 MiB.
export SWAP="$(lsblk -lnb -o PATH,TYPE,FSTYPE,SIZE "$DISK" 2>/dev/null | awk '$2 == "part" && $3 == "swap" && $4 >= 524288000 && $4 <= 549453824 { print $1; exit }')"

check "The second disk still has its GPT partition table" bash -c '[ -n "$DISK" ] && [ "$(blkid -o value -s PTTYPE "$DISK")" = gpt ]'
check "A swap partition of 512 MiB exists on the second disk" bash -c '[ -n "$SWAP" ] && [ -b "$SWAP" ]'
check "The swap partition is active" bash -c '[ -n "$SWAP" ] && swapon --noheadings --raw --show=NAME | grep -qx "$SWAP"'
check "/etc/fstab activates the swap partition at boot" bash -c '[ -n "$SWAP" ] || exit 1; for s in $(awk "\$1 !~ /^#/ && \$3 == \"swap\" { print \$1 }" /etc/fstab); do s="${s//\"/}"; case "$s" in /dev/*) d="$(readlink -f "$s")" ;; *) d="$(findfs "$s" 2>/dev/null)" ;; esac; [ "$d" = "$SWAP" ] && exit 0; done; exit 1'
check "/srv/maple is still mounted from the first partition with its data intact" bash -c 'src="$(findmnt -no SOURCE /srv/maple)" && [ -n "$src" ] && [ "/dev/$(lsblk -no PKNAME "$src" | head -n 1)" = "$DISK" ] && [ "$(blkid -o value -s LABEL "$src")" = maple_data ] && [ "$(sha256sum /srv/maple/stock.txt | cut -d" " -f1)" = "$(cat /opt/rhcsa/disk-part-02/stock.sha256)" ]'
