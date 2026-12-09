#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# No remote named loire at the start, in either installation.
bash "$LAB_DIR/tasks/qa-03/reset.sh"

command -v flatpak >/dev/null 2>&1 || { echo "flatpak is not installed on cp1. Run the node preparation again." >&2; exit 1; }
echo "Ready."
