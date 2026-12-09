#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then create the inputs the checks feed to the user's script, and the
# output they expect (root only).
bash "$LAB_DIR/tasks/sh-scripts-01/reset.sh"

D=/opt/rhcsa/sh-scripts-01
E=/root/rhcsa-backup/sh-scripts-01
mkdir -p "$D/data/charts" "$E"
chmod 700 /root/rhcsa-backup "$E"

printf 'Deneb\nSadr\nAljanah\nFawaris\nAlbireo\nAzelfafage\nRuchba\n' >"$D/data/stars.txt"
: >"$D/data/empty.txt"
printf 'one\ntwo\nthree\n' >"$D/data/north pole.txt"

printf '%s is a file with 7 lines\n' "$D/data/stars.txt" >"$E/one"
printf '%s is a directory\n%s does not exist\n%s is a file with 0 lines\n' "$D/data/charts" "$D/data/nowhere" "$D/data/empty.txt" >"$E/mixed"
printf '%s is a file with 3 lines\n' "$D/data/north pole.txt" >"$E/space"

chown -R "$LAB_USER": "$D"
echo "Ready. Write the script $D/deneb.sh as $LAB_USER. Test inputs are in $D/data."
