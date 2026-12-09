#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then create files with permissions that are too open or too closed.
bash "$LAB_DIR/tasks/tool-files-02/reset.sh"

D=/opt/rhcsa/tool-files-02
mkdir -p "$D/procyon"
printf 'Sirius is the brightest star in the night sky.\n' >"$D/sirius.txt"
printf '#!/bin/sh\necho "scanning Procyon"\n' >"$D/procyon/scan.sh"

chown -R "$LAB_USER": "$D"
chmod 755 "$D"
chmod 666 "$D/sirius.txt"
chmod 600 "$D/procyon/scan.sh"
chmod 777 "$D/procyon"
echo "Ready. Work in $D as $LAB_USER."
