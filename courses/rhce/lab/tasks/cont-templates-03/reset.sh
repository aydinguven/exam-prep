#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "rm -f /etc/nutmeg-issue; true" || true
done
rm -f /etc/nutmeg-issue
rm -rf "/home/$LAB_USER/rhce/cont-templates-03"
exit 0
