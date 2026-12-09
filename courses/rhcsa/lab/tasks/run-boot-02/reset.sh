#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

systemctl set-default multi-user.target >/dev/null 2>&1 || true
rm -rf /opt/rhcsa/run-boot-02
exit 0
