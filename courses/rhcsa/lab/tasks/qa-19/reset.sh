#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

if id mekong >/dev/null 2>&1; then
  pkill -9 -u mekong >/dev/null 2>&1 || true
  flock /run/lock/rhcsa-exam-accounts userdel -r mekong >/dev/null 2>&1 || true
fi
rm -rf /home/mekong /var/spool/mail/mekong

on_node w1 "if id mekong >/dev/null 2>&1; then pkill -9 -u mekong; flock /run/lock/rhcsa-exam-accounts userdel -r mekong; fi; rm -rf /home/mekong /var/spool/mail/mekong; true" >/dev/null 2>&1 || true
exit 0
