#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "
    systemctl disable --now mariadb >/dev/null 2>&1
    dnf -y -q remove mariadb-server >/dev/null 2>&1
    rm -rf /var/lib/mysql /srv/iridium /etc/iridium.conf
    pkill -KILL -u iridiumop >/dev/null 2>&1
    userdel -r iridiumop >/dev/null 2>&1
    groupdel iridium >/dev/null 2>&1
    true
  " || true
done
rm -rf "/home/$LAB_USER/rhce/play-modules-02"
exit 0
