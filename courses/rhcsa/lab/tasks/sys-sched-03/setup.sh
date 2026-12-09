#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/sys-sched-03/reset.sh"

S=/opt/rhcsa/sys-sched-03

rpm -q at >/dev/null 2>&1 || dnf -y install at >/dev/null
systemctl enable --now atd >/dev/null 2>&1 || true

if getent passwd 4420 >/dev/null 2>&1 || getent group 4420 >/dev/null 2>&1; then
  echo "UID or GID 4420 is already in use on this machine. The task needs it to be free." >&2
  exit 1
fi
groupadd -g 4420 garnet
useradd -u 4420 -g garnet -m garnet

mkdir -p "$S"
chmod a+rx /opt/rhcsa "$S"
printf '%s\n' '#!/usr/bin/env bash' '# Writes one line per run to a log in the home directory of the user who runs it.' 'echo "garnet audit $(date +%F_%T)" >>"$HOME/garnet-audit.log"' >"$S/garnet-audit.sh"
chmod 755 "$S/garnet-audit.sh"

echo "Ready. The user garnet and the script $S/garnet-audit.sh exist."
