#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export E=/root/rhcsa-backup/run-proc-01

check "No process named betelgeuse is running" bash -c '[ -s "$E/betelgeuse.pid" ] && ! pgrep -x betelgeuse'
check "The original capella process is still running" bash -c 'pid="$(cat "$E/capella.pid")" && [ -n "$pid" ] && [ "$(ps -o comm= -p "$pid")" = capella ]'
check "The nice value of capella is 10" bash -c 'pid="$(cat "$E/capella.pid")" && [ -n "$pid" ] && [ "$(ps -o ni= -p "$pid" | tr -d " ")" = 10 ]'
check "The active tuned profile is powersave" bash -c 'tuned-adm active | grep -q "profile: powersave$" && grep -qx powersave /etc/tuned/active_profile'
check "The tuned service is running and enabled at boot" bash -c 'systemctl is-active --quiet tuned && systemctl is-enabled --quiet tuned'
