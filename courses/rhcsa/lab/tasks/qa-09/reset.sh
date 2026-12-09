#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# On w1. The sudo rule: remove a file that is only about this task; in any other file remove
# just the lines. A file that names the lab user is never deleted.
CLEAN='
L=/run/lock/rhcsa-exam-accounts
P="thames|tiber|severn"
for f in /etc/sudoers.d/*; do
  [ -f "$f" ] || continue
  grep -Eq "$P" "$f" 2>/dev/null || continue
  if grep -q "$LAB_USER" "$f" 2>/dev/null || grep -Ev "$P" "$f" | grep -q "[^[:space:]]"; then
    grep -Ev "$P" "$f" >/root/qa-09-sudoers.new
    cat /root/qa-09-sudoers.new >"$f"
    rm -f /root/qa-09-sudoers.new
  else
    rm -f "$f"
  fi
done
if grep -Eq "^[[:space:]]*%?($P)[[:space:]]" /etc/sudoers 2>/dev/null; then
  grep -Ev "^[[:space:]]*%?($P)[[:space:]]" /etc/sudoers >/root/qa-09-sudoers.new
  cat /root/qa-09-sudoers.new >/etc/sudoers
  rm -f /root/qa-09-sudoers.new
fi
for u in tiber severn; do
  if id "$u" >/dev/null 2>&1; then
    pkill -9 -u "$u" >/dev/null 2>&1
    flock "$L" userdel -r "$u" >/dev/null 2>&1
  fi
  rm -rf "/home/$u" "/var/spool/mail/$u"
done
for g in thames tiber severn; do
  if getent group "$g" >/dev/null 2>&1; then flock "$L" groupdel "$g" >/dev/null 2>&1; fi
done
true
'
on_node w1 "LAB_USER='$LAB_USER'
$CLEAN" >/dev/null 2>&1 || true
exit 0
