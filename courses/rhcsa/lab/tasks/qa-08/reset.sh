#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Several exam scripts change accounts on w1 at the same moment: one lock for all of them.
CLEAN='
L=/run/lock/rhcsa-exam-accounts
for u in indus ganges; do
  if id "$u" >/dev/null 2>&1; then
    pkill -9 -u "$u" >/dev/null 2>&1
    flock "$L" userdel -r "$u" >/dev/null 2>&1
  fi
  rm -rf "/home/$u" "/var/spool/mail/$u"
done
for g in yukon indus ganges; do
  if getent group "$g" >/dev/null 2>&1; then flock "$L" groupdel "$g" >/dev/null 2>&1; fi
done
true
'
on_node w1 "$CLEAN" >/dev/null 2>&1 || true
exit 0
