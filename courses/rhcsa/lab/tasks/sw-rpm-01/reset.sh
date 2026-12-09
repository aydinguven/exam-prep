#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The repository definition goes first, so dnf never sees a repository without its directory.
rm -f /etc/yum.repos.d/altair.repo
for f in /etc/yum.repos.d/*.repo; do
  [ -f "$f" ] || continue
  if grep -q '^\[altair\]' "$f" 2>/dev/null; then rm -f "$f"; fi
done
for p in quasar-tools nebula-data; do
  rpm -e --nodeps "$p" >/dev/null 2>&1 || true
done
rm -rf /var/cache/dnf/altair-* /var/cache/libdnf5/altair-* 2>/dev/null || true
rm -rf /opt/rhcsa/sw-rpm-01
exit 0
