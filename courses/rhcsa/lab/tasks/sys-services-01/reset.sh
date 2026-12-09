#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

B=/root/rhcsa-backup/sys-services-01

for name in agent cache relay; do
  systemctl unmask "spruce-$name.service" >/dev/null 2>&1 || true
  systemctl disable --now "spruce-$name.service" >/dev/null 2>&1 || true
  rm -f "/usr/lib/systemd/system/spruce-$name.service" "/etc/systemd/system/spruce-$name.service"
  rm -f "/etc/systemd/system/multi-user.target.wants/spruce-$name.service"
  rm -rf "/etc/systemd/system/spruce-$name.service.d"
done
systemctl daemon-reload
systemctl reset-failed 'spruce-*.service' >/dev/null 2>&1 || true

# Put the time configuration back and make sure the time service runs.
if [ -f "$B/chrony.conf" ]; then
  cat "$B/chrony.conf" >/etc/chrony.conf
  restorecon /etc/chrony.conf 2>/dev/null || true
  rm -rf "$B"
  systemctl unmask chronyd >/dev/null 2>&1 || true
  systemctl enable chronyd >/dev/null 2>&1 || true
  systemctl restart chronyd >/dev/null 2>&1 || true
fi
exit 0
