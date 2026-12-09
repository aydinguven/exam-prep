#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/sudoers.d/cobalt
    pkill -KILL -u cobalt >/dev/null 2>&1
    userdel -r cobalt >/dev/null 2>&1
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/cfg-nodes-01"
exit 0
