#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The crontab of hazel runs hazel-report.sh at 02:30 on Monday to Friday" bash -c 'crontab -l -u hazel | grep -Eiq "^[[:space:]]*0?30[[:space:]]+0?2[[:space:]]+\*[[:space:]]+\*[[:space:]]+(1-5|mon-fri|1,2,3,4,5|mon,tue,wed,thu,fri)[[:space:]]+([^#]*[[:space:]])?/opt/rhcsa/sys-sched-01/hazel-report\.sh"'
check "The crontab of hazel holds exactly one job" bash -c '[ "$(crontab -l -u hazel | grep -Ev "^[[:space:]]*(#|$)" | grep -Evc "^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*[[:space:]]*=")" = 1 ]'
check "hazel is not allowed to use at" bash -c 'id hazel >/dev/null 2>&1 || exit 1; if [ -e /etc/at.allow ]; then ! grep -qx hazel /etc/at.allow; else grep -qx hazel /etc/at.deny; fi'
check "The lab user is still allowed to use at" bash -c 'if [ -e /etc/at.allow ]; then grep -qx "$LAB_USER" /etc/at.allow; else [ -e /etc/at.deny ] && ! grep -qx "$LAB_USER" /etc/at.deny; fi'
