#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/tool-files-02

check "sirius-hard.txt is a hard link to sirius.txt" bash -c '[ -f "$D/sirius.txt" ] && [ ! -L "$D/sirius-hard.txt" ] && [ "$D/sirius-hard.txt" -ef "$D/sirius.txt" ]'
check "procyon-current is a symbolic link to the procyon directory" bash -c '[ -L "$D/procyon-current" ] && [ "$(readlink -f "$D/procyon-current")" = "$D/procyon" ]'
check "sirius.txt has mode rw-r-----" bash -c '[ "$(stat -c %a "$D/sirius.txt")" = 640 ]'
check "The procyon directory has mode rwxr-x---" bash -c '[ -d "$D/procyon" ] && [ "$(stat -c %a "$D/procyon")" = 750 ]'
check "procyon/scan.sh has mode rwxr-xr--" bash -c '[ "$(stat -c %a "$D/procyon/scan.sh")" = 754 ]'
