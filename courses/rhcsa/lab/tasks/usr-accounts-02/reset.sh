#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

B=/root/rhcsa-backup/usr-accounts-02

for u in onyx beryl agate quartz; do
  if id "$u" >/dev/null 2>&1; then
    pkill -KILL -u "$u" >/dev/null 2>&1 || true
    userdel -r "$u" >/dev/null 2>&1 || userdel "$u" >/dev/null 2>&1 || true
  fi
  rm -rf "/home/$u" "/var/spool/mail/$u"
  # A private group left behind by a half-finished attempt.
  groupdel "$u" >/dev/null 2>&1 || true
done
groupdel kunzite >/dev/null 2>&1 || true
groupdel morganite >/dev/null 2>&1 || true

# The defaults for new accounts as setup found them.
if [ -f "$B/login.defs" ]; then
  cp -p "$B/login.defs" /etc/login.defs
  restorecon /etc/login.defs 2>/dev/null || true
fi
rm -rf "$B"
exit 0
