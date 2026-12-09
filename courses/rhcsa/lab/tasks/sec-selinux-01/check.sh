#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export DOC=/srv/sequoia/html

check "SELinux is enforcing now and in /etc/selinux/config" bash -c '[ "$(getenforce)" = Enforcing ] && grep -Eq "^SELINUX=enforcing[[:space:]]*$" /etc/selinux/config'
check "Port 8283/tcp has the type http_port_t" bash -c 'semanage port -l | awk "\$1 == \"http_port_t\" && \$2 == \"tcp\"" | tr -s " ," "\n" | grep -qx 8283'
check "The file context rules give /srv/sequoia/html a web content type" bash -c 'semanage fcontext -l -C | grep -q sequoia && matchpathcon -n "$DOC" | grep -Eq ":httpd_sys_(rw_)?content_t:" && matchpathcon -n "$DOC/index.html" | grep -Eq ":httpd_sys_(rw_)?content_t:"'
check "The files in /srv/sequoia/html carry a web content type" bash -c 'stat -c %C "$DOC" | grep -Eq ":httpd_sys_(rw_)?content_t:" && stat -c %C "$DOC/index.html" | grep -Eq ":httpd_sys_(rw_)?content_t:"'
check "The Boolean httpd_can_network_connect is on now and after a reboot" bash -c 'getsebool httpd_can_network_connect | grep -q "on$" && semanage boolean -l | grep -Eq "^httpd_can_network_connect[[:space:]]+\(on[[:space:]]*,[[:space:]]*on\)"'
check "/etc/httpd/conf.d/sequoia.conf is unchanged" cmp -s /etc/httpd/conf.d/sequoia.conf /opt/rhcsa/sec-selinux-01/sequoia.conf
check "httpd is enabled and serves the page on http://localhost:8283/" bash -c 'systemctl is-enabled -q httpd && curl -s --max-time 5 http://localhost:8283/ | grep -q "sequoia site is up"'
