#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Every boot entry has the kernel argument audit_backlog_limit=8192" bash -c 'total="$(grubby --info=ALL | grep -c "^args=")"; with="$(grubby --info=ALL | grep "^args=" | grep -Ec "(^args=\"?|[[:space:]])audit_backlog_limit=8192([[:space:]]|\"|$)")"; [ "$total" -gt 0 ] && [ "$total" = "$with" ]'
check "No boot entry has the argument twice or with another value" bash -c 'args="$(grubby --info=ALL | grep "^args=")"; [ -n "$args" ] || exit 1; echo "$args" | grep -Eq "audit_backlog_limit=.*audit_backlog_limit=" && exit 1; echo "$args" | grep -oE "audit_backlog_limit=[^[:space:]\"]*" | grep -qvx "audit_backlog_limit=8192" && exit 1; exit 0'
check "The default kernel is unchanged" bash -c '[ -s /opt/rhcsa/sys-services-02/default-kernel ] && [ "$(grubby --default-kernel)" = "$(cat /opt/rhcsa/sys-services-02/default-kernel)" ]'
