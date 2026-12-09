#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/bismuth.conf /etc/bismuth.stamp
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/role-roles-01"
exit 0
