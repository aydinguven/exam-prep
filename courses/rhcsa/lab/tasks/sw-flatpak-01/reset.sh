#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

if command -v flatpak >/dev/null 2>&1; then
  # A user who forgot sudo installs into their own home: remove that too.
  as_user "flatpak uninstall --user -y --noninteractive io.mpv.Mpv" >/dev/null 2>&1 || true
  as_user "flatpak uninstall --user -y --noninteractive --unused" >/dev/null 2>&1 || true
  as_user "flatpak remote-delete --user --force flathub" >/dev/null 2>&1 || true
  flatpak uninstall --system -y --noninteractive io.mpv.Mpv >/dev/null 2>&1 || true
  flatpak uninstall --system -y --noninteractive --unused >/dev/null 2>&1 || true
  flatpak remote-delete --system --force flathub >/dev/null 2>&1 || true
fi
exit 0
