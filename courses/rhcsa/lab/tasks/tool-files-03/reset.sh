#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

rm -rf /opt/rhcsa/tool-files-03 /root/rhcsa-backup/tool-files-03
if id topaz >/dev/null 2>&1; then
  pkill -KILL -u topaz >/dev/null 2>&1 || true
  userdel topaz >/dev/null 2>&1 || true
fi
rm -rf /var/spool/mail/topaz
groupdel topaz >/dev/null 2>&1 || true
exit 0
