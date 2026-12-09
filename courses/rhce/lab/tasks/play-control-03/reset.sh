#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -rf /etc/barium
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/play-control-03"
exit 0
