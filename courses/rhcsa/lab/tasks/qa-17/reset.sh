#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Back to the target setup found on w1. Never leave graphical.target: the lab machines have no
# graphical interface.
RESTORE='
B=/root/rhcsa-backup/qa-17
cur="$(systemctl get-default 2>/dev/null)"
t=""
if [ -s "$B/default-target" ]; then t="$(cat "$B/default-target")"; fi
if [ -z "$t" ] && [ "$cur" = graphical.target ]; then t=multi-user.target; fi
if [ "$t" = graphical.target ]; then t=multi-user.target; fi
if [ -n "$t" ] && [ "$t" != "$cur" ]; then systemctl set-default "$t" >/dev/null 2>&1; fi
rm -rf "$B"
true
'
on_node w1 "$RESTORE" >/dev/null 2>&1 || true
exit 0
