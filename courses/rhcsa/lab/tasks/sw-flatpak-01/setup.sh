#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start without the Flathub remote and without the application.
bash "$LAB_DIR/tasks/sw-flatpak-01/reset.sh"

command -v flatpak >/dev/null 2>&1 || dnf -y -q install flatpak
echo "Ready. No Flatpak remote named flathub is configured."
