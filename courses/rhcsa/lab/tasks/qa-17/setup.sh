#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-17/reset.sh"

# Remember the default target of w1, then set graphical.target. Nothing is isolated: the running
# system does not change, and without a display manager graphical.target boots like multi-user.
on_node w1 'B=/root/rhcsa-backup/qa-17; mkdir -p "$B" && systemctl get-default >"$B/default-target" && systemctl set-default graphical.target >/dev/null 2>&1 && [ "$(systemctl get-default)" = graphical.target ]'
echo "Ready. This task is done on w1."
