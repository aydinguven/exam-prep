#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

rm -f /etc/sudoers.d/andromeda
for u in spica regulus; do
  if id "$u" >/dev/null 2>&1; then
    pkill -KILL -u "$u" >/dev/null 2>&1 || true
    userdel -r "$u" >/dev/null 2>&1 || userdel "$u" >/dev/null 2>&1 || true
  fi
  rm -rf "/home/$u" "/var/spool/mail/$u"
  groupdel "$u" >/dev/null 2>&1 || true
done
groupdel andromeda >/dev/null 2>&1 || true
rm -rf /root/rhcsa-backup/usr-sudo-01
exit 0
