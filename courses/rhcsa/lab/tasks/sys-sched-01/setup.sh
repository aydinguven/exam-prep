#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/sys-sched-01/reset.sh"

B=/root/rhcsa-backup/sys-sched-01
S=/opt/rhcsa/sys-sched-01

rpm -q cronie >/dev/null 2>&1 || dnf -y install cronie >/dev/null
rpm -q at >/dev/null 2>&1 || dnf -y install at >/dev/null
systemctl enable --now crond >/dev/null 2>&1 || true
systemctl enable --now atd >/dev/null 2>&1 || true

# Remember how the at access files looked, so reset can put them back.
mkdir -p "$B" "$S"
if [ -e /etc/at.allow ]; then cp -p /etc/at.allow "$B/at.allow"; else touch "$B/no-at.allow"; fi
if [ -e /etc/at.deny ]; then cp -p /etc/at.deny "$B/at.deny"; else touch "$B/no-at.deny"; fi

useradd -m hazel

chmod a+rx /opt/rhcsa "$S"
printf '%s\n' '#!/usr/bin/env bash' '# Writes one line per run to a log in the home directory of the user who runs it.' 'echo "hazel report $(date +%F_%T)" >>"$HOME/hazel-report.log"' >"$S/hazel-report.sh"
chmod 755 "$S/hazel-report.sh"

echo "Ready. The user hazel and the script $S/hazel-report.sh exist."
