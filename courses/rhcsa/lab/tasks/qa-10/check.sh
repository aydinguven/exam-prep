#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export PIDFILE=/root/rhcsa-backup/qa-10/calc.pid

check "The active tuning profile is the recommended one and tuned starts at boot" bash -c 'rec="$(tuned-adm recommend)" && [ -n "$rec" ] && [ "$(tuned-adm active | sed -n "s/^Current active profile:[[:space:]]*//p" | tr -d "[:space:]")" = "$rec" ] && systemctl is-enabled -q tuned && systemctl is-active -q tuned'
check "The seine-calc process that setup started is still running, with a nice value of 12" bash -c 'pid="$(cat "$PIDFILE")" && [ -n "$pid" ] && [ "$pid" != 0 ] && tr "\0" " " <"/proc/$pid/cmdline" | grep -q "qa-10/seine-[c]alc" && [ "$(ps -o ni= -p "$pid" | tr -d " ")" = 12 ]'
