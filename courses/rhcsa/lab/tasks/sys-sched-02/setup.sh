#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/sys-sched-02/reset.sh"

S=/opt/rhcsa/sys-sched-02
mkdir -p "$S/bin"
chmod a+rx /opt/rhcsa "$S" "$S/bin"
printf '%s\n' '#!/usr/bin/env bash' '# One line per run.' 'echo "rowan sweep ran at $(date +%F_%T)" >>/opt/rhcsa/sys-sched-02/rowan-sweep.log' >"$S/bin/rowan-sweep.sh"
chmod 755 "$S/bin/rowan-sweep.sh"
# A directory named bin under /opt is labelled bin_t by the policy, which systemd may execute.
restorecon -R "$S" 2>/dev/null || true

echo "Ready. The script $S/bin/rowan-sweep.sh exists; no unit runs it yet."
