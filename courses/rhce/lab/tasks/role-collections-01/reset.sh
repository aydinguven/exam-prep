#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/gallium-stamp
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/role-collections-01" /opt/rhce/role-collections-01
exit 0
