#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" '
    crontab -r -u rhodium >/dev/null 2>&1
    for u in rhodium osmium ruthenium; do
      pkill -KILL -u "$u" >/dev/null 2>&1
      userdel -r "$u" >/dev/null 2>&1
    done
    groupdel palladium >/dev/null 2>&1
    if semanage boolean -l 2>/dev/null | grep -Eq "^daemons_dump_core +\([^)]*on"; then
      setsebool -P daemons_dump_core off >/dev/null 2>&1
    fi
    true
  ' || true
done
rm -rf "/home/$LAB_USER/rhce/auto-system-02"
exit 0
