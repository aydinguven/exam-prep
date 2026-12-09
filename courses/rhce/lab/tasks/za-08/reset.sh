#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in cp1 w1 w2; do
  on_node "$node" "
    rm -rf /opt/curlew /srv/curlew
    rm -f /etc/curlew-role /etc/curlew-primary /etc/curlew.conf /etc/curlew-done
    true
  " || true
done
rm -f "/home/$LAB_USER/rhce/exam-a/curlew.yml"
exit 0
