#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-07/reset.sh"

D=/opt/rhcsa/qa-07
mkdir -p "$D/archive"
echo "oder quarterly report" >"$D/report.txt"
chmod -R a+rX "$D"
echo "Ready. Sample names are in $D."
