#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

rm -rf /opt/rhcsa/run-logs-01 /root/rhcsa-backup/run-logs-01
on_node w1 "rm -rf /opt/rhcsa/run-logs-01" >/dev/null 2>&1 || true

# Take out every explicit Storage= setting, so journald is back to its default (auto).
# /var/log/journal is left alone: removing it would throw away the machine's logs.
CHANGED=0
for f in /etc/systemd/journald.conf /etc/systemd/journald.conf.d/*.conf; do
  [ -f "$f" ] || continue
  if grep -Eq '^[[:space:]]*Storage[[:space:]]*=' "$f"; then
    sed -i -E '/^[[:space:]]*Storage[[:space:]]*=/d' "$f" || true
    CHANGED=1
  fi
done
rm -f /etc/systemd/journald.conf.d/polaris.conf
if [ "$CHANGED" = 1 ]; then systemctl restart systemd-journald >/dev/null 2>&1 || true; fi
exit 0
