#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The role itself belongs to the task that installs it and stays.
for node in cp1 w1 w2; do
  on_node "$node" "
    rm -f /etc/finch-note /etc/gannet-note
    true
  " || true
done
rm -f "/home/$LAB_USER/rhce/exam-a/finch.yml"
exit 0
