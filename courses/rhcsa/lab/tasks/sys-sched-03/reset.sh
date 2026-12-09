#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The jobs first, while the user name still exists in the queue listing.
for j in $(LC_ALL=C atq 2>/dev/null | awk '$NF == "garnet" { print $1 }'); do atrm "$j" 2>/dev/null || true; done
if id garnet >/dev/null 2>&1; then
  pkill -KILL -u garnet >/dev/null 2>&1 || true
  userdel -r garnet >/dev/null 2>&1 || userdel garnet >/dev/null 2>&1 || true
fi
rm -rf /home/garnet /var/spool/mail/garnet
groupdel garnet >/dev/null 2>&1 || true
rm -rf /opt/rhcsa/sys-sched-03
exit 0
