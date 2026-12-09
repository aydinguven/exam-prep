#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/tool-files-01
export E=/root/rhcsa-backup/tool-files-01

check "lyra.tar.gz is a gzip-compressed tar archive" bash -c 'gzip -t "$D/lyra.tar.gz" && tar -tzf "$D/lyra.tar.gz" >/dev/null'
check "lyra.tar.gz holds every file of the lyra directory with paths that start with lyra/" bash -c '[ -s "$E/all" ] && tar -tf "$D/lyra.tar.gz" | grep -v "/$" | LC_ALL=C sort | cmp -s - "$E/all" && tar -xOf "$D/lyra.tar.gz" lyra/catalog/stars.txt | cmp -s - "$D/lyra/catalog/stars.txt"'
check "lyra-logs.tar.bz2 is a bzip2-compressed tar archive" bash -c 'bzip2 -t "$D/lyra-logs.tar.bz2" && tar -tjf "$D/lyra-logs.tar.bz2" >/dev/null'
check "lyra-logs.tar.bz2 holds only the files of lyra/logs with paths that start with lyra/logs/" bash -c '[ -s "$E/logs" ] && tar -tf "$D/lyra-logs.tar.bz2" | grep -v "/$" | LC_ALL=C sort | cmp -s - "$E/logs"'
check "draco.tar.gz is unpacked below /opt/rhcsa/tool-files-01/restore" bash -c 'grep -qx "Draco chart, revision 7" "$D/restore/draco/chart.txt" && [ -f "$D/restore/draco/notes/thuban.txt" ]'
check "The lyra directory and draco.tar.gz are still in place" bash -c '[ -f "$D/draco.tar.gz" ] && [ "$(cd "$D" && find lyra -type f | wc -l)" = "$(wc -l <"$E/all")" ]'
