#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/sec-ssh-01/reset.sh"

useradd -m poplar
on_node w1 "id poplar >/dev/null 2>&1 || useradd -m poplar"

# The umask other users have today, so the check can tell a system-wide change from a personal one.
mkdir -p /opt/rhcsa/sec-ssh-01
runuser -l "$LAB_USER" -c umask 2>/dev/null | tail -n 1 >/opt/rhcsa/sec-ssh-01/lab-umask || true

echo "Ready. The user poplar exists on cp1 and on w1, without keys."
