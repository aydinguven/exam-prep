#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "The policy has a local rule that labels /srv/orinoco and its content httpd_sys_content_t" bash -c 'semanage fcontext -l -C | grep -E "^/srv/orinoco" | grep -q ":httpd_sys_content_t:"'
check "/srv/orinoco and /srv/orinoco/index.html carry the type httpd_sys_content_t" bash -c 'stat -c %C /srv/orinoco | grep -q ":httpd_sys_content_t:" && stat -c %C /srv/orinoco/index.html | grep -q ":httpd_sys_content_t:"'
check "TCP port 8303 has the port type http_port_t" bash -c 'semanage port -l | grep -E "^http_port_t[[:space:]]+tcp[[:space:]]" | grep -Eq "[[:space:],]8303(,|[[:space:]]*$)"'
check "Boolean httpd_use_nfs is on now and after a reboot, and SELinux is enforcing" bash -c '[ "$(getsebool httpd_use_nfs)" = "httpd_use_nfs --> on" ] && semanage boolean -l | grep -Eq "^httpd_use_nfs[[:space:]]+\([[:space:]]*on[[:space:]]*,[[:space:]]*on[[:space:]]*\)" && [ "$(getenforce)" = Enforcing ] && grep -Eq "^SELINUX=enforcing[[:space:]]*$" /etc/selinux/config'
