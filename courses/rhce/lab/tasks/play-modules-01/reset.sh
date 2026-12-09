#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    systemctl disable --now httpd >/dev/null 2>&1
    rm -f /var/www/html/index.html
    dnf -y -q remove httpd >/dev/null 2>&1
    firewall-cmd --quiet --permanent --remove-service=http 2>/dev/null
    firewall-cmd --quiet --remove-service=http 2>/dev/null
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/play-modules-01"
exit 0
