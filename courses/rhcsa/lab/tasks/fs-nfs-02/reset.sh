#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Client side.
umount -f -l /alder/shared 2>/dev/null || true
rm -f /etc/auto.master.d/alder.autofs /etc/auto.alder
sed -i '\#^/alder[[:space:]]#d' /etc/auto.master 2>/dev/null || true
fstab_drop /srv/nfs/alder
systemctl try-restart autofs >/dev/null 2>&1 || true
umount -f -l /alder 2>/dev/null || true
rmdir /alder/shared /alder 2>/dev/null || true

# The automounter as setup found it.
B=/root/rhcsa-backup/fs-nfs-02
if [ -d "$B" ]; then
  if [ -e "$B/autofs-was-enabled" ]; then systemctl enable autofs >/dev/null 2>&1 || true; else systemctl disable autofs >/dev/null 2>&1 || true; fi
  if [ -e "$B/autofs-was-active" ]; then systemctl start autofs >/dev/null 2>&1 || true; else systemctl stop autofs >/dev/null 2>&1 || true; fi
  rm -rf "$B"
fi

# Server side: only this task's export. nfs-server and its firewall services stay on,
# because w2 is the file server for other tasks too.
on_node w2 "rm -f /etc/exports.d/fs-nfs-02.exports; rm -rf /srv/nfs/alder; if systemctl is-active -q nfs-server; then exportfs -ra; fi; true" >/dev/null 2>&1 || true
exit 0
