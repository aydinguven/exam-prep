#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/qa-04
export B=/root/rhcsa-backup/qa-04

check "tigris.txt holds exactly the lines of shipments.log that contain tigris in any case" bash -c '[ -s "$D/tigris.txt" ] && grep -i tigris "$B/shipments.log" | cmp -s - "$D/tigris.txt"'
check "found holds a copy of every regular file below data that is owned by amur" bash -c '[ -s "$B/expected" ] && [ -d "$D/found" ] || exit 1; while read -r rel; do f="$(find "$D/found" -type f -name "$(basename "$rel")" | head -n 1)"; [ -n "$f" ] && cmp -s "$f" "$B/data/$rel" || exit 1; done <"$B/expected"'
check "found holds no other file and the copies are owned by amur" bash -c '[ -s "$B/expected" ] && [ -d "$D/found" ] && [ "$(find "$D/found" -type f -printf "%f\n" | sort)" = "$(sed "s#.*/##" "$B/expected" | sort)" ] && [ -z "$(find "$D/found" -type f ! -user amur)" ]'
