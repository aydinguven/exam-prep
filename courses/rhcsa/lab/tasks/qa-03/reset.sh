#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

if command -v flatpak >/dev/null 2>&1; then
  flatpak remote-delete --system --force loire >/dev/null 2>&1 || true
  as_user "flatpak remote-delete --user --force loire" >/dev/null 2>&1 || true
fi
exit 0
