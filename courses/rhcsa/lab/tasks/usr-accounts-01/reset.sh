#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for u in castor pollux mira; do
  if id "$u" >/dev/null 2>&1; then
    pkill -KILL -u "$u" >/dev/null 2>&1 || true
    userdel -r "$u" >/dev/null 2>&1 || userdel "$u" >/dev/null 2>&1 || true
  fi
  rm -rf "/home/$u" "/var/spool/mail/$u"
  # A private group left behind by a half-finished attempt.
  groupdel "$u" >/dev/null 2>&1 || true
done
groupdel gemini >/dev/null 2>&1 || true
exit 0
