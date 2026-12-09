#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

ACCOUNT_LOCK=/run/lock/rhcsa-exam-accounts

systemctl disable --now tagus-sweep.timer >/dev/null 2>&1 || true
systemctl stop tagus-sweep.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/tagus-sweep.timer /etc/systemd/system/tagus-sweep.service
rm -rf /etc/systemd/system/tagus-sweep.timer.d /etc/systemd/system/tagus-sweep.service.d
rm -f /etc/systemd/system/timers.target.wants/tagus-sweep.timer
systemctl daemon-reload
systemctl reset-failed tagus-sweep.timer tagus-sweep.service >/dev/null 2>&1 || true
rm -f /usr/local/bin/tagus-sweep

if id tagus >/dev/null 2>&1; then
  crontab -r -u tagus >/dev/null 2>&1 || true
  pkill -9 -u tagus >/dev/null 2>&1 || true
  flock "$ACCOUNT_LOCK" userdel -r tagus >/dev/null 2>&1 || true
fi
rm -f /var/spool/cron/tagus
rm -rf /home/tagus /var/spool/mail/tagus
exit 0
