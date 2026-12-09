#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The backends: the small web service, its content and its firewall port.
for node in w1 w2; do
  on_node "$node" "
    systemctl disable --now anise-web >/dev/null 2>&1
    rm -f /etc/systemd/system/anise-web.service
    systemctl daemon-reload
    rm -rf /srv/anise-web
    firewall-cmd --quiet --permanent --remove-port=18081/tcp 2>/dev/null
    firewall-cmd --quiet --remove-port=18081/tcp 2>/dev/null
    true
  " || true
done

# The balancer on cp1: haproxy, its configuration and the SELinux boolean of the role.
systemctl disable --now haproxy >/dev/null 2>&1 || true
dnf -y -q remove haproxy >/dev/null 2>&1 || true
rm -rf /etc/haproxy
if getsebool haproxy_connect_any 2>/dev/null | grep -q 'on$'; then
  setsebool -P haproxy_connect_any off >/dev/null 2>&1 || true
fi
rm -rf "/home/$LAB_USER/rhce/role-roles-04" /opt/rhce/role-roles-04
exit 0
