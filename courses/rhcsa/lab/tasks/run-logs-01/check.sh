#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/run-logs-01
export E=/root/rhcsa-backup/run-logs-01

check "The journald configuration sets Storage=persistent" bash -c 'systemd-analyze cat-config systemd/journald.conf 2>/dev/null | grep -E "^[[:space:]]*Storage[[:space:]]*=" | tail -n 1 | tr -d "[:space:]" | grep -qix "Storage=persistent"'
check "The journal is being written below /var/log/journal" bash -c '[ -n "$(find /var/log/journal -name system.journal 2>/dev/null)" ]'
check "polaris-errors.log holds the three polaris entries of priority err and above" bash -c 'grep -q "code E1" "$D/polaris-errors.log" && grep -q "code E2" "$D/polaris-errors.log" && grep -q "code E3" "$D/polaris-errors.log"'
check "polaris-errors.log holds no entry of lower priority" bash -c '[ -s "$D/polaris-errors.log" ] && ! grep -Eq "heartbeat|drift" "$D/polaris-errors.log"'
check "polaris-remote.conf on cp1 is identical to the file on w1" bash -c '[ -s "$E/remote" ] && cmp -s "$D/polaris-remote.conf" "$E/remote"'
check "polaris-errors.log has been copied to the inbox directory on w1" bash -c 'on_node w1 "grep -q E1 /opt/rhcsa/run-logs-01/inbox/polaris-errors.log"'
