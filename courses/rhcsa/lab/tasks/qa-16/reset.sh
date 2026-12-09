#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Put the time configuration back and make sure the time service runs and starts at boot.
B=/root/rhcsa-backup/qa-16
if [ -f "$B/chrony.conf" ]; then
  cat "$B/chrony.conf" >/etc/chrony.conf
  restorecon /etc/chrony.conf 2>/dev/null || true
  systemctl unmask chronyd >/dev/null 2>&1 || true
  systemctl enable chronyd >/dev/null 2>&1 || true
  systemctl restart chronyd >/dev/null 2>&1 || true
fi
rm -rf "$B"
exit 0
