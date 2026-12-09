#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then start two background processes: one that burns CPU and one that must
# keep running. Their PIDs are recorded where only root can read them.
bash "$LAB_DIR/tasks/run-proc-01/reset.sh"

D=/opt/rhcsa/run-proc-01
E=/root/rhcsa-backup/run-proc-01
mkdir -p "$D" "$E"
chmod 700 /root/rhcsa-backup "$E"

# The runaway process. It stops by itself after two hours so a forgotten lab does not
# stay at full load.
cat >"$D/betelgeuse" <<'EOF'
#!/bin/bash
end=$((SECONDS + 7200))
while [ "$SECONDS" -lt "$end" ]; do :; done
EOF

# The process that must survive, with a new priority.
cat >"$D/capella" <<'EOF'
#!/bin/bash
end=$((SECONDS + 14400))
while [ "$SECONDS" -lt "$end" ]; do sleep 2; done
EOF
chmod 755 "$D/betelgeuse" "$D/capella"

setsid nohup "$D/betelgeuse" </dev/null >/dev/null 2>&1 &
setsid nohup "$D/capella" </dev/null >/dev/null 2>&1 &

wait_for 10 pgrep -x betelgeuse || { echo "The process betelgeuse did not start." >&2; exit 1; }
wait_for 10 pgrep -x capella || { echo "The process capella did not start." >&2; exit 1; }
pgrep -o -x betelgeuse >"$E/betelgeuse.pid"
pgrep -o -x capella >"$E/capella.pid"
echo "Ready. Two processes named betelgeuse and capella are running as root."
