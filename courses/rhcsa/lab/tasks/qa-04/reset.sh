#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

rm -rf /opt/rhcsa/qa-04 /root/rhcsa-backup/qa-04
if id amur >/dev/null 2>&1; then
  pkill -9 -u amur >/dev/null 2>&1 || true
  flock /run/lock/rhcsa-exam-accounts userdel -r amur >/dev/null 2>&1 || true
fi
if getent group amur >/dev/null 2>&1; then
  flock /run/lock/rhcsa-exam-accounts groupdel amur >/dev/null 2>&1 || true
fi
rm -f /var/spool/mail/amur
exit 0
