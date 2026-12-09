#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# The repository definition goes first, so dnf never sees a repository without its directory.
# It is removed wherever it was defined, but never a file that a package owns.
for f in /etc/yum.repos.d/*.repo; do
  [ -f "$f" ] || continue
  grep -q '^\[rhine\]' "$f" 2>/dev/null || continue
  if rpm -qf "$f" >/dev/null 2>&1; then
    echo "qa-02: $f belongs to a package and contains [rhine]; remove that section by hand." >&2
  else
    rm -f "$f"
  fi
done

if rpm -q rhine-tools >/dev/null 2>&1; then
  rpm -e --nodeps rhine-tools >/dev/null 2>&1 || { sleep 20; rpm -e --nodeps rhine-tools >/dev/null 2>&1; } || true
fi
rm -rf /var/cache/dnf/rhine-* /var/cache/libdnf5/rhine-* 2>/dev/null || true
rm -rf /opt/rhcsa/qa-02
exit 0
