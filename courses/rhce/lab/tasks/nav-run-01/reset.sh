#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/titanium-banner /etc/titanium-marker /etc/titanium-audit
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/nav-run-01" /opt/rhce/nav-run-01
exit 0
