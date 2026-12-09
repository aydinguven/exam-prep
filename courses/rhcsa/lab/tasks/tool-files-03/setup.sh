#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then build a tree of files with different owners, sizes and ages, and record
# the right answers where only root can read them.
bash "$LAB_DIR/tasks/tool-files-03/reset.sh"

D=/opt/rhcsa/tool-files-03
E=/root/rhcsa-backup/tool-files-03
T="$D/topaz-mine"

if getent passwd 4410 >/dev/null 2>&1 || getent group 4410 >/dev/null 2>&1; then
  echo "UID or GID 4410 is already in use on this machine. The task needs it to be free." >&2
  exit 1
fi
groupadd -g 4410 topaz
useradd -u 4410 -g topaz -M -s /sbin/nologin topaz

mkdir -p "$T/north" "$T/south/deep" "$T/east" "$E"
chmod 700 /root/rhcsa-backup "$E"

# mk <path below the tree> <size> <owner> <mode> <modification date, or "now">
# The sizes are apparent sizes (sparse files), which is what find -size and ls -l look at.
mk() {
  truncate -s "$2" "$T/$1"
  chown "$3" "$T/$1"
  chmod "$4" "$T/$1"
  if [ "$5" != now ]; then touch -d "$5" "$T/$1"; fi
}
mk north/ledger.dat 300K topaz:topaz 640 "2025-01-10 09:30:00"
mk north/notes.txt 2K root:root 644 now
mk south/survey.bin 2M root:root 644 "2024-06-01 14:00:00"
mk south/deep/core-a.log 1500K topaz:topaz 600 now
mk south/deep/core-b.log 10K root:root 644 "2025-03-03 08:15:00"
mk east/map.txt 1K topaz:topaz 644 "2023-11-20 17:45:00"
mk east/index.txt 600K "$LAB_USER": 644 now
mk east/gravel.dat 900K topaz:topaz 660 "2025-08-15 11:00:00"

# Expected answers, written by hand and not with find.
printf '%s\n' "$T/east/gravel.dat" "$T/east/index.txt" "$T/south/deep/core-a.log" "$T/south/survey.bin" | LC_ALL=C sort >"$E/large.txt"
printf '%s\n' "$T/east/gravel.dat" "$T/east/map.txt" "$T/north/ledger.dat" "$T/south/deep/core-b.log" "$T/south/survey.bin" | LC_ALL=C sort >"$E/old.txt"
for f in north/ledger.dat south/deep/core-a.log east/map.txt east/gravel.dat; do
  printf '%s %s\n' "$(basename "$f")" "$(stat -c '%U %a %Y' "$T/$f")"
done | LC_ALL=C sort >"$E/owned.txt"

chmod a+rx /opt/rhcsa
chmod 755 "$D"
chown "$LAB_USER": "$D"
echo "Ready. The tree is in $T; the user topaz owns some of its files."
