#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

B=/root/rhcsa-backup/sec-selinux-01

# SELinux back to enforcing, whatever was tried.
setenforce 1 2>/dev/null || true
if [ -f /etc/selinux/config ] && ! grep -q '^SELINUX=enforcing' /etc/selinux/config; then
  sed -i 's/^SELINUX=.*/SELINUX=enforcing/' /etc/selinux/config || true
fi

# The site, the port label and every local file context rule for it.
rm -f /etc/httpd/conf.d/sequoia.conf
semanage port -d -t http_port_t -p tcp 8283 >/dev/null 2>&1 || true
for p in $(semanage fcontext -l -C -n 2>/dev/null | awk '{ print $1 }' | grep -F sequoia); do
  semanage fcontext -d "$p" >/dev/null 2>&1 || true
done
rm -rf /srv/sequoia /opt/rhcsa/sec-selinux-01

# The Boolean and httpd as setup found them.
if [ -d "$B" ]; then
  if [ -e "$B/boolean-was-on" ]; then setsebool -P httpd_can_network_connect on 2>/dev/null || true; else setsebool -P httpd_can_network_connect off 2>/dev/null || true; fi
  if [ -e "$B/httpd-was-enabled" ]; then systemctl enable httpd >/dev/null 2>&1 || true; else systemctl disable httpd >/dev/null 2>&1 || true; fi
  if [ -e "$B/httpd-was-active" ]; then systemctl restart httpd >/dev/null 2>&1 || true; else systemctl stop httpd >/dev/null 2>&1 || true; fi
  systemctl reset-failed httpd >/dev/null 2>&1 || true
  rm -rf "$B"
fi
exit 0
