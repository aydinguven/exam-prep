#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then create a directory to archive and an archive to unpack.
bash "$LAB_DIR/tasks/tool-files-01/reset.sh"

D=/opt/rhcsa/tool-files-01
E=/root/rhcsa-backup/tool-files-01
mkdir -p "$D/lyra/catalog" "$D/lyra/logs" "$E"
chmod 700 /root/rhcsa-backup "$E"

printf 'Lyra observation project\n' >"$D/lyra/README"
printf 'Vega\nSheliak\nSulafat\nDelta Lyrae\n' >"$D/lyra/catalog/stars.txt"
printf 'Epsilon Lyrae\nZeta Lyrae\n' >"$D/lyra/catalog/doubles.txt"
seq 1 400 | sed 's/^/night 1 exposure /' >"$D/lyra/logs/night1.log"
seq 1 400 | sed 's/^/night 2 exposure /' >"$D/lyra/logs/night2.log"

# The archive the user unpacks.
TMP="$(mktemp -d)"
mkdir -p "$TMP/draco/notes"
printf 'Draco chart, revision 7\n' >"$TMP/draco/chart.txt"
printf 'Thuban was the pole star\n' >"$TMP/draco/notes/thuban.txt"
tar -czf "$D/draco.tar.gz" -C "$TMP" draco
rm -rf "$TMP"

# What the two new archives must list (files only).
(cd "$D" && find lyra -type f | LC_ALL=C sort) >"$E/all"
(cd "$D" && find lyra/logs -type f | LC_ALL=C sort) >"$E/logs"

chown -R "$LAB_USER": "$D"
echo "Ready. Work in $D as $LAB_USER."
