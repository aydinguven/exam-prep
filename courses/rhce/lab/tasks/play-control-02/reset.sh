#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /usr/local/bin/aluminium-clean /usr/local/bin/aluminium-probe
    rm -f /etc/aluminium-health /etc/aluminium-status /etc/aluminium-done
    rm -rf /var/lib/aluminium
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/play-control-02"
exit 0
