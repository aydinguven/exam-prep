#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

pkill -KILL -u poplar 2>/dev/null || true
userdel -r poplar >/dev/null 2>&1 || true
rm -rf /home/poplar /var/spool/mail/poplar /opt/rhcsa/sec-ssh-01

on_node w1 "pkill -KILL -u poplar; userdel -r poplar; rm -rf /home/poplar /var/spool/mail/poplar; true" >/dev/null 2>&1 || true
exit 0
