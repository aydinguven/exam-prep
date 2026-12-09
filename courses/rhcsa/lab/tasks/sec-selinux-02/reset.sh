#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

B=/root/rhcsa-backup/sec-selinux-02

# The file as setup found it, and in any case enforcing: now and at boot.
if [ -f "$B/config" ]; then cp -p "$B/config" /etc/selinux/config; fi
if grep -q '^SELINUX=' /etc/selinux/config 2>/dev/null; then
  sed -i 's/^SELINUX=.*/SELINUX=enforcing/' /etc/selinux/config
else
  echo 'SELINUX=enforcing' >>/etc/selinux/config
fi
restorecon /etc/selinux/config 2>/dev/null || true
setenforce 1 2>/dev/null || true

rm -rf /opt/rhcsa/sec-selinux-02 "$B"
exit 0
