#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# All four accounts and both groups on all three machines, in case a play ran against the wrong hosts.
for node in cp1 w1 w2; do
  on_node "$node" '
    for u in robin swift ibis stork; do
      pkill -KILL -u "$u" >/dev/null 2>&1
      userdel -r "$u" >/dev/null 2>&1
    done
    groupdel lark_devs >/dev/null 2>&1
    groupdel lark_mgrs >/dev/null 2>&1
    true
  ' || true
done
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/lark.yml" "$DIR/lark-users.yml"
rm -rf /opt/rhce/za-13
exit 0
