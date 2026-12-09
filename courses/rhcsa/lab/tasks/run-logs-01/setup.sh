#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then write some journal entries under the identifier polaris and put a file
# on w1 for the user to fetch.
bash "$LAB_DIR/tasks/run-logs-01/reset.sh"

D=/opt/rhcsa/run-logs-01
E=/root/rhcsa-backup/run-logs-01
mkdir -p "$D" "$E"
chmod 700 /root/rhcsa-backup "$E"
chown "$LAB_USER": "$D"

logger -t polaris -p user.info "polaris heartbeat ok"
logger -t polaris -p user.err "polaris alignment failed code E1"
logger -t polaris -p user.warning "polaris drift within limits"
logger -t polaris -p user.err "polaris tracking lost code E2"
logger -t polaris -p user.info "polaris heartbeat ok"
logger -t polaris -p user.crit "polaris mount stalled code E3"

TOKEN="polaris-$(date +%s)-$RANDOM"
printf 'calibration_id = %s\n' "$TOKEN" >"$E/remote"
on_node w1 "mkdir -p $D/inbox && printf '%s\n' 'calibration_id = $TOKEN' > $D/polaris-remote.conf && chown -R $LAB_USER: $D && chmod 755 /opt/rhcsa $D"
echo "Ready. Journal entries with the identifier polaris exist, and w1 holds $D/polaris-remote.conf."
