#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "rowan-sweep.service runs /opt/rhcsa/sys-sched-02/bin/rowan-sweep.sh" bash -c '[ -f /etc/systemd/system/rowan-sweep.service ] && [ "$(systemctl show -p LoadState --value rowan-sweep.service)" = loaded ] && systemctl show -p ExecStart --value rowan-sweep.service | grep -qF /opt/rhcsa/sys-sched-02/bin/rowan-sweep.sh'
check "rowan-sweep.timer starts rowan-sweep.service every day at 03:20" bash -c '[ -f /etc/systemd/system/rowan-sweep.timer ] && [ "$(systemctl show -p Unit --value rowan-sweep.timer)" = rowan-sweep.service ] && systemctl show -p TimersCalendar --value rowan-sweep.timer | grep -qF "OnCalendar=*-*-* 03:20:00"'
check "rowan-sweep.timer is enabled" bash -c '[ "$(systemctl is-enabled rowan-sweep.timer 2>/dev/null)" = enabled ]'
check "rowan-sweep.timer is active" systemctl is-active -q rowan-sweep.timer
