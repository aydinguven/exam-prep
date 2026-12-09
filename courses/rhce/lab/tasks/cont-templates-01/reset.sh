#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/vanadium.conf
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/cont-templates-01"
exit 0
