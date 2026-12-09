#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Client side.
umount -f -l /mnt/larch 2>/dev/null || true
fstab_drop /mnt/larch
fstab_drop w2:/srv/nfs/larch
rmdir /mnt/larch 2>/dev/null || true

# Server side: only this task's export. nfs-server and its firewall services stay on,
# because w2 is the file server for other tasks too.
on_node w2 "rm -f /etc/exports.d/fs-nfs-01.exports; rm -rf /srv/nfs/larch; if systemctl is-active -q nfs-server; then exportfs -ra; fi; true" >/dev/null 2>&1 || true
exit 0
