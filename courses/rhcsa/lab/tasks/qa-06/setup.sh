#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-06/reset.sh"

S=/opt/rhcsa/qa-06/samples
mkdir -p "$S/old"
seq 1 12 | sed 's/^/north entry /' >"$S/north.log"
: >"$S/south.log"
seq 1 7 | sed 's/^/west entry /' >"$S/west.log"
seq 1 5 | sed 's/^/note /' >"$S/notes.txt"
seq 1 4 | sed 's/^/east entry /' >"$S/old/east.log"
chmod -R a+rX /opt/rhcsa/qa-06
echo "Ready. Sample files are in $S."
