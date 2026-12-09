#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" '
    for u in turmeric coriander cinnamon vanilla mustard; do
      pkill -KILL -u "$u" >/dev/null 2>&1
      userdel -r "$u" >/dev/null 2>&1
    done
    groupdel saffrondev >/dev/null 2>&1
    groupdel saffronmgr >/dev/null 2>&1
    true
  ' || true
done
rm -rf "/home/$LAB_USER/rhce/auto-system-03"
exit 0
