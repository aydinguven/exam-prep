#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    pkill -KILL -u lithium >/dev/null 2>&1
    userdel -r lithium >/dev/null 2>&1
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/cont-vault-01"
exit 0
