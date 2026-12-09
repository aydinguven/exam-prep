#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" '
    semanage fcontext -d "/srv/sumac-data(/.*)?" >/dev/null 2>&1
    rm -rf /srv/sumac-data /etc/sumac
    groupdel sumac >/dev/null 2>&1
    true
  ' || true
done
rm -rf "/home/$LAB_USER/rhce/play-modules-03" /opt/rhce/play-modules-03
exit 0
