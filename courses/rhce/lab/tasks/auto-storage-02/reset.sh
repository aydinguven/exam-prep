#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -rf /etc/manganese
    rm -f /var/tmp/manganese-conf.tar.gz
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/auto-storage-02"
exit 0
