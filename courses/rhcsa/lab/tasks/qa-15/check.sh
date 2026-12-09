#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "User tagus has a cron job that runs /usr/bin/logger tagus-heartbeat at 14:23 every day" bash -c 'crontab -l -u tagus | grep -Eq "^[[:space:]]*23[[:space:]]+14[[:space:]]+\*[[:space:]]+\*[[:space:]]+\*[[:space:]]+/usr/bin/logger[[:space:]]+\"?tagus-heartbeat\"?[[:space:]]*$"'
check "Timer tagus-sweep.timer exists and triggers tagus-sweep.service" bash -c 'systemctl cat tagus-sweep.timer >/dev/null 2>&1 && [ "$(systemctl show -p Unit --value tagus-sweep.timer)" = tagus-sweep.service ]'
check "The timer fires every day at 03:15" bash -c 'v="$(systemctl cat tagus-sweep.timer 2>/dev/null | sed -n "s/^OnCalendar=[[:space:]]*//p")"; [ -n "$v" ] && [ "$(echo "$v" | wc -l)" -eq 1 ] && a="$(systemd-analyze calendar --iterations=3 "$v" 2>/dev/null | grep -E "elapse|Iter")" && b="$(systemd-analyze calendar --iterations=3 "*-*-* 03:15:00" 2>/dev/null | grep -E "elapse|Iter")" && [ -n "$a" ] && [ "$a" = "$b" ]'
check "The timer is enabled and active" bash -c 'systemctl is-enabled tagus-sweep.timer && systemctl is-active tagus-sweep.timer'
