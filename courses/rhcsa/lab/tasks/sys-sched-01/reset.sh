#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

B=/root/rhcsa-backup/sys-sched-01

crontab -r -u hazel >/dev/null 2>&1 || true
for j in $(atq 2>/dev/null | awk '$NF == "hazel" { print $1 }'); do atrm "$j" 2>/dev/null || true; done
pkill -KILL -u hazel 2>/dev/null || true
userdel -r hazel >/dev/null 2>&1 || true
rm -rf /home/hazel /var/spool/mail/hazel /var/spool/cron/hazel

# Put the at access files back as setup found them.
if [ -d "$B" ]; then
  if [ -f "$B/at.allow" ]; then cp -p "$B/at.allow" /etc/at.allow; elif [ -e "$B/no-at.allow" ]; then rm -f /etc/at.allow; fi
  if [ -f "$B/at.deny" ]; then cp -p "$B/at.deny" /etc/at.deny; elif [ -e "$B/no-at.deny" ]; then rm -f /etc/at.deny; fi
  restorecon /etc/at.allow /etc/at.deny 2>/dev/null || true
  rm -rf "$B"
fi
sed -i '/^hazel$/d' /etc/at.deny 2>/dev/null || true
if [ -e /etc/at.allow ]; then sed -i '/^hazel$/d' /etc/at.allow 2>/dev/null || true; fi

rm -rf /opt/rhcsa/sys-sched-01
exit 0
