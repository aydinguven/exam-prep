#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NET=10.77.31.0/24
export RULE='rule family="ipv4" source address="10.77.31.0/24" reject'

check "Service imaps is allowed at runtime and permanently" bash -c 'firewall-cmd -q --query-service=imaps && firewall-cmd -q --permanent --query-service=imaps'
check "Port 5180/tcp is open at runtime and permanently" bash -c 'firewall-cmd -q --query-port=5180/tcp && firewall-cmd -q --permanent --query-port=5180/tcp'
check "Traffic from 10.77.31.0/24 is rejected at runtime and permanently" bash -c '{ firewall-cmd -q --query-rich-rule="$RULE" || [ "$(firewall-cmd --get-zone-of-source="$NET" 2>/dev/null)" = block ]; } && { firewall-cmd -q --permanent --query-rich-rule="$RULE" || [ "$(firewall-cmd --permanent --get-zone-of-source="$NET" 2>/dev/null)" = block ]; }'
check "The ssh service is still allowed at runtime and permanently" bash -c 'firewall-cmd -q --query-service=ssh && firewall-cmd -q --permanent --query-service=ssh'
check "firewalld is enabled and running" bash -c 'systemctl is-enabled -q firewalld && systemctl is-active -q firewalld'
