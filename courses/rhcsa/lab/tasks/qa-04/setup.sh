#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/qa-04/reset.sh"

D=/opt/rhcsa/qa-04
B=/root/rhcsa-backup/qa-04
mkdir -p "$D" "$B"

# Part 1: a log in which one word appears in several spellings.
words=(tigris Tigris TIGRIS harbour depot quay tIgRiS canal)
: >"$D/shipments.log"
for i in $(seq 1 240); do
  w="${words[$((i * 7 % 8))]}"
  printf '2026-11-%02d crate %04d routed via %s dock %d\n' "$((i % 28 + 1))" "$((i * 37))" "$w" "$((i % 9))" >>"$D/shipments.log"
done
cp "$D/shipments.log" "$B/shipments.log"

# Part 2: a tree in which some files belong to amur.
# Several exam setups create accounts at the same moment: one lock for all of them, fixed ids.
flock /run/lock/rhcsa-exam-accounts useradd -u 3440 -M -s /sbin/nologin amur

mkdir -p "$D/data/north" "$D/data/south/2025" "$D/data/east"
OWN="north/ledger-01.dat south/ledger-02.dat south/2025/ledger-03.dat east/tally.csv delta-notes.txt"
OTHER="north/readme.txt south/manifest.txt south/2025/index.csv east/depot.dat summary.txt"
n=0
for rel in $OWN $OTHER; do
  n=$((n + 1))
  printf 'record %02d of %s\n' "$n" "$rel" >"$D/data/$rel"
done
chown -R "$LAB_USER": "$D"
for rel in $OWN; do chown amur:amur "$D/data/$rel"; done
# Two things that look like a match and are not: a directory of amur, and a file whose group is amur.
chown amur: "$D/data/east"
chgrp amur "$D/data/south/manifest.txt"
chmod -R a+rX "$D"

printf '%s\n' $OWN >"$B/expected"
cp -a "$D/data" "$B/data"
echo "Ready. Work in $D."
