#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The repository definition goes first, so dnf never sees a repository without its directory.
rm -f /etc/yum.repos.d/rigel.repo
for f in /etc/yum.repos.d/*.repo; do
  [ -f "$f" ] || continue
  if grep -q '^\[rigel\]' "$f" 2>/dev/null; then rm -f "$f"; fi
done
for p in pulsar magnetar; do
  rpm -e --nodeps "$p" >/dev/null 2>&1 || true
done
rm -rf /var/cache/dnf/rigel-* /var/cache/libdnf5/rigel-* 2>/dev/null || true
rm -rf /opt/rhcsa/sw-rpm-02
exit 0
