#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/tool-shell-01
export E=/root/rhcsa-backup/tool-shell-01

check "orion-errors.txt holds exactly the ERROR and CRITICAL lines in their original order" bash -c 'cmp -s "$D/orion-errors.txt" "$E/errors"'
check "orion-timeout.txt holds exactly the lines that end with timeout" bash -c 'cmp -s "$D/orion-timeout.txt" "$E/timeout"'
check "orion-count.txt holds only the number of lines without DEBUG" bash -c '[ -s "$E/count" ] && [ "$(tr -d "[:space:]" <"$D/orion-count.txt")" = "$(cat "$E/count")" ]'
check "orion-hosts.txt lists each IP address once in sorted order" bash -c 'cmp -s "$D/orion-hosts.txt" "$E/hosts"'
check "orion-out.txt holds the normal output of the ls command and no error message" bash -c '[ "$(cat "$D/orion-out.txt")" = "$D/orion.log" ]'
check "orion-err.txt holds the error message of the ls command and nothing else" bash -c '[ "$(wc -l <"$D/orion-err.txt")" = 1 ] && grep -q "orion-missing" "$D/orion-err.txt" && grep -q "No such file" "$D/orion-err.txt"'
