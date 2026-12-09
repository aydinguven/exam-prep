#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-16/reset.sh"

# chrony is installed by the node preparation. Keep its configuration, then switch the service
# off so that turning it on is part of the task.
B=/root/rhcsa-backup/qa-16
mkdir -p "$B"
[ -f /etc/chrony.conf ] || { echo "chrony is not installed on cp1. Run the node preparation again." >&2; exit 1; }
cp -p /etc/chrony.conf "$B/chrony.conf"
systemctl disable --now chronyd >/dev/null 2>&1 || true
echo "Ready. chronyd on cp1 is stopped and disabled."
