#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-15/reset.sh"

# cron is not in the list of prepared packages. No dnf call when it is already there.
command -v crontab >/dev/null 2>&1 || dnf -y -q install cronie || { sleep 20; dnf -y -q install cronie; }
systemctl enable --now crond >/dev/null 2>&1 || true

# Several exam setups create accounts at the same moment: one lock for all of them, fixed ids.
flock /run/lock/rhcsa-exam-accounts useradd -u 3450 -m tagus

cat >/usr/local/bin/tagus-sweep <<'EOF'
#!/bin/bash
/usr/bin/logger -t tagus-sweep "sweep done"
EOF
chmod 755 /usr/local/bin/tagus-sweep

cat >/etc/systemd/system/tagus-sweep.service <<'EOF'
[Unit]
Description=Tagus sweep

[Service]
Type=oneshot
ExecStart=/usr/local/bin/tagus-sweep
EOF
systemctl daemon-reload
echo "Ready. User tagus and tagus-sweep.service exist."
