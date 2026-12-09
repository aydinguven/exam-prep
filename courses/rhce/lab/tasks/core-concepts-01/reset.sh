#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/copper-adhoc /etc/copper-report.txt /etc/ansible/facts.d/copper.fact
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/core-concepts-01"
exit 0
