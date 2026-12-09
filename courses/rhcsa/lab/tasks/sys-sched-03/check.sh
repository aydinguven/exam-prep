#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The user garnet has exactly one job in the at queue" bash -c '[ "$(LC_ALL=C atq | awk "\$NF == \"garnet\"" | wc -l)" = 1 ]'
check "The job is due at 12:00 on 1 January 2031" bash -c 'LC_ALL=C atq | awk "\$NF == \"garnet\"" | grep -Eq "Jan +1 12:00:00 2031"'
check "The job runs /opt/rhcsa/sys-sched-03/garnet-audit.sh" bash -c 'j="$(LC_ALL=C atq | awk "\$NF == \"garnet\" { print \$1 }" | head -n 1)" && [ -n "$j" ] && at -c "$j" | grep -v "^#" | grep -q "/opt/rhcsa/sys-sched-03/garnet-audit\.sh"'
