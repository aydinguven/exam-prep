#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    rm -f /etc/motd.d/antimony
    semanage port -d -t http_cache_port_t -p tcp 8977 >/dev/null 2>&1
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/role-roles-02" /opt/rhce/role-roles-02
exit 0
