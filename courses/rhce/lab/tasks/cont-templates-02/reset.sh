#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "rm -f /etc/clove-hosts; true" || true
done
rm -f /etc/clove-hosts
rm -rf "/home/$LAB_USER/rhce/cont-templates-02"
exit 0
