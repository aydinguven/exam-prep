#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

pkill -KILL -u aspen 2>/dev/null || true
userdel -r aspen >/dev/null 2>&1 || true
rm -rf /home/aspen /var/spool/mail/aspen
groupdel aspen_staff >/dev/null 2>&1 || true
groupdel aspen >/dev/null 2>&1 || true
rm -rf /opt/rhcsa/fs-local-02
exit 0
