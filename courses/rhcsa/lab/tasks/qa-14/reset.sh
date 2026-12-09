#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Client side. The task does not say which files to use, so look for the name everywhere the
# automounter reads: drop-in master maps, the master map, map files, and /etc/fstab.
umount -f -l /garonne/shared 2>/dev/null || true
for f in /etc/auto.master.d/*.autofs /etc/auto.*; do
  [ -f "$f" ] || continue
  grep -q garonne "$f" 2>/dev/null || continue
  if [ "$f" = /etc/auto.master ] || rpm -qf "$f" >/dev/null 2>&1 || grep -v garonne "$f" | grep -q '[^[:space:]]'; then
    sed -i '/garonne/d' "$f" 2>/dev/null || true
  else
    rm -f "$f"
  fi
done
fstab_drop garonne || true
systemctl stop garonne-shared.automount garonne-shared.mount >/dev/null 2>&1 || true
systemctl try-restart autofs >/dev/null 2>&1 || true
umount -f -l /garonne/shared 2>/dev/null || true
umount -f -l /garonne 2>/dev/null || true
rmdir /garonne/shared /garonne 2>/dev/null || true

# The automounter as setup found it.
B=/root/rhcsa-backup/qa-14
if [ -d "$B" ]; then
  if [ -e "$B/autofs-was-enabled" ]; then systemctl enable autofs >/dev/null 2>&1 || true; else systemctl disable autofs >/dev/null 2>&1 || true; fi
  if [ -e "$B/autofs-was-active" ]; then systemctl start autofs >/dev/null 2>&1 || true; else systemctl stop autofs >/dev/null 2>&1 || true; fi
  rm -rf "$B"
fi

# Server side: only this task's export. nfs-server and its firewall services stay on,
# because w2 is the file server for other tasks too.
on_node w2 "rm -f /etc/exports.d/qa-14.exports; rm -rf /srv/nfs/garonne; if systemctl is-active -q nfs-server; then exportfs -ra; fi; true" >/dev/null 2>&1 || true
exit 0
