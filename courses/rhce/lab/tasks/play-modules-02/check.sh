#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

BOTH='for n in w1 w2; do on_node "$n" "$1" || exit 1; done'

check "iridium.yml passes the syntax check" as_user "cd ~/rhce/play-modules-02 && ansible-playbook --syntax-check iridium.yml"
check "mariadb-server is installed on both nodes" bash -c "$BOTH" _ 'rpm -q mariadb-server'
check "mariadb is running and enabled on both nodes" bash -c "$BOTH" _ 'systemctl is-active mariadb && systemctl is-enabled mariadb'
check "The user iridiumop is in the group iridium and has the shell /sbin/nologin on both nodes" bash -c "$BOTH" _ 'id -nG iridiumop | grep -qw iridium && [ "$(getent passwd iridiumop | cut -d: -f7)" = /sbin/nologin ]'
check "/srv/iridium is a directory with owner iridiumop, group iridium and mode 2770 on both nodes" bash -c "$BOTH" _ '[ -d /srv/iridium ] && [ "$(stat -c %U:%G:%a /srv/iridium)" = iridiumop:iridium:2770 ]'
check "/srv/iridium/README holds the line Managed by Ansible with group iridium and mode 0640 on both nodes" bash -c "$BOTH" _ 'grep -qx "Managed by Ansible" /srv/iridium/README && [ "$(stat -c %G:%a /srv/iridium/README)" = iridium:640 ]'
check "/etc/iridium.conf has level=high as its only level line and still has owner=nobody on both nodes" bash -c "$BOTH" _ '[ "$(grep -c "^level=" /etc/iridium.conf)" = 1 ] && grep -qx level=high /etc/iridium.conf && grep -qx owner=nobody /etc/iridium.conf'
