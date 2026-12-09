#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then write the log file and the expected answers (root only).
bash "$LAB_DIR/tasks/tool-shell-01/reset.sh"

D=/opt/rhcsa/tool-shell-01
E=/root/rhcsa-backup/tool-shell-01
mkdir -p "$D" "$E"
chmod 700 /root/rhcsa-backup "$E"

cat >"$D/orion.log" <<'EOF'
2026-03-01 08:00:01 INFO 10.0.0.5 session opened
2026-03-01 08:00:07 DEBUG 10.0.0.5 cache warm
2026-03-01 08:01:15 ERROR 10.0.0.9 disk quota exceeded
2026-03-01 08:02:40 INFO 192.168.5.3 no error reported
2026-03-01 08:03:02 WARN 172.16.4.2 upstream timeout
2026-03-01 08:03:30 DEBUG 10.0.1.7 timeout value is 30
2026-03-01 08:04:11 CRITICAL 10.0.0.9 database unreachable
2026-03-01 08:05:00 INFO 10.0.0.5 session closed
2026-03-01 08:05:48 ERROR 172.16.4.2 connection timeout
2026-03-01 08:06:19 DEBUG 192.168.5.3 retry scheduled
2026-03-01 08:07:27 WARN 10.0.1.7 slow reply
2026-03-01 08:08:03 ERROR 10.0.1.7 certificate expired
2026-03-01 08:09:55 INFO 192.168.5.3 backup finished
2026-03-01 08:10:12 DEBUG 10.0.0.9 heartbeat
2026-03-01 08:11:44 CRITICAL 192.168.5.3 read timeout
2026-03-01 08:12:30 INFO 172.16.4.2 timeout cleared after restart
EOF

grep -E 'ERROR|CRITICAL' "$D/orion.log" >"$E/errors"
grep -E 'timeout$' "$D/orion.log" >"$E/timeout"
grep -vc 'DEBUG' "$D/orion.log" >"$E/count" || true
grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' "$D/orion.log" | LC_ALL=C sort -u >"$E/hosts"

chown -R "$LAB_USER": "$D"
echo "Ready. Work in $D as $LAB_USER."
