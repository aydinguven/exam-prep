#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/qa-05

check "volga.tar.bz2 is a bzip2 compressed tar archive of the directory volga" bash -c 'bzip2 -t "$D/volga.tar.bz2" && l="$(tar -tjf "$D/volga.tar.bz2")" && echo "$l" | grep -q "volga/release-1/app.conf$" && echo "$l" | grep -q "volga/release-2/app.conf$" && echo "$l" | grep -q "volga/notes.txt$" && echo "$l" | grep -q "volga/run.sh$"'
check "volga-current is a symbolic link to the directory release-2" bash -c '[ -L "$D/volga-current" ] && [ "$(readlink -f "$D/volga-current")" = "$D/volga/release-2" ]'
check "volga-notes is a hard link to volga/notes.txt" bash -c '[ -f "$D/volga-notes" ] && [ ! -L "$D/volga-notes" ] && [ "$D/volga-notes" -ef "$D/volga/notes.txt" ]'
check "volga/run.sh has mode 750" bash -c '[ "$(stat -c %a "$D/volga/run.sh")" = 750 ]'
