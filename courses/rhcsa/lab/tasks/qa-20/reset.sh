#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Never leave SELinux permissive.
setenforce 1 2>/dev/null || true
if grep -q '^SELINUX=' /etc/selinux/config 2>/dev/null && ! grep -q '^SELINUX=enforcing' /etc/selinux/config; then
  sed 's/^SELINUX=.*/SELINUX=enforcing/' /etc/selinux/config >/etc/selinux/config.qa-20-new
  cat /etc/selinux/config.qa-20-new >/etc/selinux/config
  rm -f /etc/selinux/config.qa-20-new
fi

# Local file context rules for the directory, whatever pattern was used.
semanage fcontext -l -C 2>/dev/null | awk '/^\/srv\/orinoco/ { print $1 }' | while read -r spec; do
  semanage fcontext -d "$spec" >/dev/null 2>&1 || true
done

if semanage port -l -C 2>/dev/null | grep -Eq '(^|[[:space:],])8303(,|[[:space:]]*$)'; then
  semanage port -d -p tcp 8303 >/dev/null 2>&1 || true
fi

# setsebool -P rebuilds the policy and is slow: only when the value is not already off.
if semanage boolean -l 2>/dev/null | grep -Eq '^httpd_use_nfs[[:space:]]+\([^)]*on[^)]*\)' || getsebool httpd_use_nfs 2>/dev/null | grep -q 'on$'; then
  setsebool -P httpd_use_nfs off >/dev/null 2>&1 || true
fi

rm -rf /srv/orinoco
exit 0
