#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Only this task's three remotes, in the system installation and, in case sudo was forgotten,
# in the lab user's own. Other remotes are not touched.
if command -v flatpak >/dev/null 2>&1; then
  for r in turquoise obsidian emerald; do
    as_user "flatpak remote-delete --user --force $r" >/dev/null 2>&1 || true
    flatpak remote-delete --system --force "$r" >/dev/null 2>&1 || true
  done
fi
exit 0
