#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
UNIT=cka-f-linux-01.service

on_node w1 "systemctl stop $UNIT 2>/dev/null; rm -f /etc/systemd/system/$UNIT; systemctl daemon-reload"
rm -rf /opt/cka/f-linux-01 /root/cka-backup/f-linux-01
