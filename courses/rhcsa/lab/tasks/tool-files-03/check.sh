#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/tool-files-03
export E=/root/rhcsa-backup/tool-files-03

check "topaz-copy holds exactly the files owned by topaz" bash -c '[ -s "$E/owned.txt" ] && [ "$(ls -A "$D/topaz-copy" | LC_ALL=C sort)" = "$(cut -d" " -f1 "$E/owned.txt")" ]'
check "The copies kept owner, permissions and modification time" bash -c '[ -s "$E/owned.txt" ] && cd "$D/topaz-copy" && [ "$(stat -c "%n %U %a %Y" * | LC_ALL=C sort)" = "$(cat "$E/owned.txt")" ]'
check "topaz-large.txt lists exactly the files larger than 500 KiB" bash -c '[ -s "$E/large.txt" ] && [ "$(sed "s/[[:space:]]*\$//" "$D/topaz-large.txt" | grep -v "^\$" | LC_ALL=C sort)" = "$(cat "$E/large.txt")" ]'
check "topaz-old.txt lists exactly the files modified more than 90 days ago" bash -c '[ -s "$E/old.txt" ] && [ "$(sed "s/[[:space:]]*\$//" "$D/topaz-old.txt" | grep -v "^\$" | LC_ALL=C sort)" = "$(cat "$E/old.txt")" ]'
