#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Remove only this task's two rules, from the running and the stored configuration. No reload:
# a reload would also drop runtime rules that other tasks may have on w1.
on_node w1 "firewall-cmd -q --zone=public --remove-service=amqp; firewall-cmd -q --permanent --zone=public --remove-service=amqp; firewall-cmd -q --zone=public --remove-port=7433/tcp; firewall-cmd -q --permanent --zone=public --remove-port=7433/tcp; true" >/dev/null 2>&1 || true
exit 0
