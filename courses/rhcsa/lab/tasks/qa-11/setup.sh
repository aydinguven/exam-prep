#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then write journal entries under the identifier rhone and make the target
# directory on w1.
bash "$LAB_DIR/tasks/qa-11/reset.sh"

D=/opt/rhcsa/qa-11
mkdir -p "$D"
chmod 755 /opt/rhcsa "$D"
chown "$LAB_USER": "$D"

logger -t rhone -p user.info "rhone gauge reading ok"
logger -t rhone -p user.err "rhone sluice jammed code R1"
logger -t rhone -p user.warning "rhone level rising slowly"
logger -t rhone -p user.err "rhone pump stalled code R2"
logger -t rhone -p user.info "rhone gauge reading ok"
logger -t rhone -p user.crit "rhone bank breached code R3"

on_node w1 "mkdir -p $D/inbox && chown -R $LAB_USER: $D && chmod 755 /opt/rhcsa $D $D/inbox"
echo "Ready. Journal entries with the identifier rhone exist, and w1 has the directory $D/inbox."
