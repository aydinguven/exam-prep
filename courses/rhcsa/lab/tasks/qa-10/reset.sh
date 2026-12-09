#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

systemctl stop seine-calc.service >/dev/null 2>&1 || true
systemctl reset-failed seine-calc.service >/dev/null 2>&1 || true
pkill -9 -f "/opt/rhcsa/qa-10/seine-[c]alc" >/dev/null 2>&1 || true
rm -rf /opt/rhcsa/qa-10 /root/rhcsa-backup/qa-10

# Back to the profile tuned recommends for this machine.
if command -v tuned-adm >/dev/null 2>&1; then
  systemctl enable --now tuned >/dev/null 2>&1 || true
  rec="$(tuned-adm recommend 2>/dev/null || true)"
  if [ -n "$rec" ]; then tuned-adm profile "$rec" >/dev/null 2>&1 || true; fi
fi
exit 0
