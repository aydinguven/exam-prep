#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# All three machines, in case the playbook was run against the wrong hosts.
for node in cp1 w1 w2; do
  on_node "$node" "
    rm -f /etc/sudoers.d/wren
    pkill -KILL -u wren >/dev/null 2>&1
    userdel -r wren >/dev/null 2>&1
    true
  " || true
done
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/wren.yml" "$DIR/wren_key" "$DIR/wren_key.pub"
exit 0
