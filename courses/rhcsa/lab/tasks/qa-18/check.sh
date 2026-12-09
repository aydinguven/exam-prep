#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Service amqp is allowed in the public zone on w1 now" on_node w1 "firewall-cmd --zone=public --query-service=amqp"
check "Service amqp is allowed in the permanent configuration" on_node w1 "firewall-cmd --permanent --zone=public --query-service=amqp"
check "Port 7433/tcp is open in the public zone on w1 now" on_node w1 "firewall-cmd --zone=public --query-port=7433/tcp"
check "Port 7433/tcp is open in the permanent configuration" on_node w1 "firewall-cmd --permanent --zone=public --query-port=7433/tcp"
check "The ssh service is still allowed on w1" on_node w1 "firewall-cmd --zone=public --query-service=amqp && firewall-cmd --zone=public --query-service=ssh && firewall-cmd --permanent --zone=public --query-service=ssh"
