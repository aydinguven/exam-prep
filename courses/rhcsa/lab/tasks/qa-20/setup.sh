#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# No local rule, no port label, Boolean off, and a directory with the default label.
bash "$LAB_DIR/tasks/qa-20/reset.sh"

mkdir -p /srv/orinoco
echo "orinoco" >/srv/orinoco/index.html
restorecon -R /srv/orinoco 2>/dev/null || true
echo "Ready. /srv/orinoco exists with the default label."
