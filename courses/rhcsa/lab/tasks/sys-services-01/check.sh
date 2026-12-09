#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "/etc/chrony.conf has a server line for w2 with iburst" bash -c 'grep -E "^[[:space:]]*server[[:space:]]+w2([[:space:]]|$)" /etc/chrony.conf | grep -qw iburst'
check "No other server, pool or peer line is active in /etc/chrony.conf" bash -c '[ "$(grep -Ec "^[[:space:]]*(server|pool|peer)[[:space:]]" /etc/chrony.conf)" = 1 ]'
check "chronyd is enabled, running and uses w2 as its source" bash -c 'ip="$(getent hosts w2 | cut -d" " -f1 | head -n 1)"; [ -n "$ip" ] && systemctl is-enabled -q chronyd && systemctl is-active -q chronyd && chronyc -n sources | grep -qF " $ip "'
check "spruce-cache.service is enabled and running" bash -c '[ "$(systemctl is-enabled spruce-cache.service 2>/dev/null)" = enabled ] && systemctl is-active -q spruce-cache.service'
check "spruce-relay.service is stopped and disabled" bash -c '[ "$(systemctl is-enabled spruce-relay.service 2>/dev/null)" = disabled ] && ! systemctl is-active -q spruce-relay.service'
check "spruce-agent.service is stopped and masked" bash -c '[ "$(systemctl is-enabled spruce-agent.service 2>/dev/null)" = masked ] && ! systemctl is-active -q spruce-agent.service'
