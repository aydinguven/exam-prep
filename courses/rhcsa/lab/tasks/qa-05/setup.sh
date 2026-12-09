#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-05/reset.sh"

D=/opt/rhcsa/qa-05
mkdir -p "$D/volga/release-1" "$D/volga/release-2"
echo "version=1" >"$D/volga/release-1/app.conf"
echo "version=2" >"$D/volga/release-2/app.conf"
printf 'Release notes\n- release-2 is current\n' >"$D/volga/notes.txt"
printf '#!/bin/bash\necho "volga release $(cat "$(dirname "$0")/release-2/app.conf")"\n' >"$D/volga/run.sh"
chmod 644 "$D/volga/run.sh"

chown -R "$LAB_USER": "$D"
echo "Ready. Work in $D."
