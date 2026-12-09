#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Client side. The task does not prescribe file names, so the user's files are found by content:
# map files that name the share, and master map entries for /rhome or for one of those maps.
pkill -KILL -u larimar >/dev/null 2>&1 || true
umount -f -l /rhome/larimar 2>/dev/null || true
for m in /etc/auto.*; do
  [ -f "$m" ] || continue
  case "$m" in /etc/auto.master | /etc/auto.misc | /etc/auto.net | /etc/auto.smb) continue ;; esac
  if grep -q 'w2:/rhome' "$m" 2>/dev/null; then
    for f in /etc/auto.master.d/*.autofs; do
      [ -f "$f" ] || continue
      if grep -qF "$m" "$f" 2>/dev/null; then rm -f "$f"; fi
    done
    sed -i "\\#[[:space:]]$m\\([[:space:]]\\|\$\\)#d" /etc/auto.master 2>/dev/null || true
    rm -f "$m"
  fi
done
for f in /etc/auto.master.d/*.autofs; do
  [ -f "$f" ] || continue
  if grep -q '^/rhome[[:space:]]' "$f" 2>/dev/null; then rm -f "$f"; fi
done
sed -i '\#^/rhome[[:space:]]#d' /etc/auto.master 2>/dev/null || true
fstab_drop /rhome/larimar
systemctl try-restart autofs >/dev/null 2>&1 || true
umount -f -l /rhome/larimar 2>/dev/null || true
umount -f -l /rhome 2>/dev/null || true

# The automounter as setup found it.
B=/root/rhcsa-backup/fs-nfs-03
if [ -d "$B" ]; then
  if [ -e "$B/autofs-was-enabled" ]; then systemctl enable autofs >/dev/null 2>&1 || true; else systemctl disable autofs >/dev/null 2>&1 || true; fi
  if [ -e "$B/autofs-was-active" ]; then systemctl start autofs >/dev/null 2>&1 || true; else systemctl stop autofs >/dev/null 2>&1 || true; fi
  rm -rf "$B"
fi

# The user on cp1. Never with -r: the home directory, if still mounted, is the server's.
userdel larimar >/dev/null 2>&1 || true
groupdel larimar >/dev/null 2>&1 || true
rm -rf /var/spool/mail/larimar
rmdir /rhome/larimar /rhome 2>/dev/null || true

# Server side: only this task's export, user and directory. nfs-server and its firewall
# services stay on, because w2 is the file server for other tasks too.
on_node w2 "rm -f /etc/exports.d/fs-nfs-03.exports; if systemctl is-active -q nfs-server; then exportfs -ra; fi; pkill -KILL -u larimar; userdel larimar; groupdel larimar; rm -rf /rhome/larimar /var/spool/mail/larimar; rmdir /rhome; true" >/dev/null 2>&1 || true
exit 0
