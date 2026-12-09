#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start without this task's three remotes, then add the two the user has to deal with.
# No application is installed: only the small description file is downloaded.
bash "$LAB_DIR/tasks/sw-flatpak-02/reset.sh"

command -v flatpak >/dev/null 2>&1 || dnf -y -q install flatpak
URL=https://dl.flathub.org/repo/flathub.flatpakrepo

flatpak remote-add --system emerald "$URL" >/dev/null || { echo "The remote emerald could not be added. cp1 needs internet access to dl.flathub.org." >&2; exit 1; }
flatpak remote-add --system obsidian "$URL" >/dev/null || { echo "The remote obsidian could not be added." >&2; exit 1; }
flatpak remote-modify --system --enable obsidian >/dev/null 2>&1 || true

echo "Ready. The system-wide Flatpak remotes emerald and obsidian exist and are enabled."
