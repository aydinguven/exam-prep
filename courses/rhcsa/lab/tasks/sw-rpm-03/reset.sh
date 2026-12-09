#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# --allmatches: a failed attempt may have left two versions of one package installed.
for p in tourmaline-utils amethyst-core sapphire-docs; do
  rpm -e --nodeps --allmatches "$p" >/dev/null 2>&1 || true
done
rm -rf /opt/rhcsa/sw-rpm-03
exit 0
