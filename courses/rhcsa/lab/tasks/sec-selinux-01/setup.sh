#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/sec-selinux-01/reset.sh"

B=/root/rhcsa-backup/sec-selinux-01
S=/opt/rhcsa/sec-selinux-01
mkdir -p "$B" "$S"

rpm -q httpd >/dev/null 2>&1 || dnf -y install httpd >/dev/null
rpm -q curl >/dev/null 2>&1 || rpm -q curl-minimal >/dev/null 2>&1 || dnf -y install curl >/dev/null

# Remember what reset has to put back.
if systemctl is-enabled -q httpd 2>/dev/null; then touch "$B/httpd-was-enabled"; fi
if systemctl is-active -q httpd 2>/dev/null; then touch "$B/httpd-was-active"; fi
if getsebool httpd_can_network_connect | grep -q 'on$'; then touch "$B/boolean-was-on"; fi

# The moved site: a document root with a type httpd may not read...
mkdir -p /srv/sequoia/html
echo "sequoia site is up" >/srv/sequoia/html/index.html
chmod 755 /srv/sequoia /srv/sequoia/html
chmod 644 /srv/sequoia/html/index.html
chcon -R -t var_t /srv/sequoia

# ...and a port httpd may not bind.
printf '%s\n' 'Listen 8283' '<VirtualHost *:8283>' '    DocumentRoot "/srv/sequoia/html"' '    <Directory "/srv/sequoia/html">' '        Require all granted' '    </Directory>' '</VirtualHost>' >/etc/httpd/conf.d/sequoia.conf
restorecon /etc/httpd/conf.d/sequoia.conf 2>/dev/null || true
cp /etc/httpd/conf.d/sequoia.conf "$S/sequoia.conf"

setsebool -P httpd_can_network_connect off

# httpd is expected to fail here: that is the task.
systemctl stop httpd >/dev/null 2>&1 || true
systemctl disable httpd >/dev/null 2>&1 || true
systemctl start httpd >/dev/null 2>&1 || true

echo "Ready. httpd is configured for port 8283 and /srv/sequoia/html and does not start."
