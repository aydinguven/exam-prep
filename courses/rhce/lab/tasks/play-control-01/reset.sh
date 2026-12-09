#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -rf /srv/magnesium /etc/magnesium-tier
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/play-control-01"
exit 0
