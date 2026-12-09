#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in cp1 w1 w2; do
  on_node "$node" "
    rm -f /etc/osprey-banner /etc/osprey-marker /etc/osprey-audit
    true
  " || true
done
DIR="/home/$LAB_USER/rhce/exam-a"
rm -f "$DIR/osprey.yml" "$DIR/ansible-navigator.yml" "$DIR/ansible-navigator.log"
rm -rf /opt/rhce/za-04
exit 0
