#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "w2 is the only time server in the configuration of the time service on cp1" bash -c 'ip="$(getent hosts w2 | cut -d" " -f1 | head -n 1)"; [ -n "$ip" ] || exit 1; l="$(cat /etc/chrony.conf /etc/chrony.d/*.conf 2>/dev/null | grep -E "^[[:space:]]*(server|pool|peer)[[:space:]]")"; [ "$(echo "$l" | grep -c .)" = 1 ] && echo "$l" | grep -Eq "^[[:space:]]*(server|pool)[[:space:]]+(w2|$ip)([[:space:]]|\$)"'
check "The time service is running, starts at boot and has w2 as a source" bash -c 'ip="$(getent hosts w2 | cut -d" " -f1 | head -n 1)"; [ -n "$ip" ] && systemctl is-enabled -q chronyd && systemctl is-active -q chronyd && chronyc -n sources | grep -qF " $ip "'
