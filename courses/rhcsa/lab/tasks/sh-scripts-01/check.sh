#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/sh-scripts-01
export E=/root/rhcsa-backup/sh-scripts-01
export S=/opt/rhcsa/sh-scripts-01/deneb.sh

check "deneb.sh exists and the lab user can execute it" bash -c '[ -f "$S" ] && as_user "test -x $S"'
check "Without arguments it prints a usage line on standard error only and exits with 2" bash -c 'out="$(as_user "timeout 10 $S" 2>/dev/null)"; rc=$?; [ "$rc" = 2 ] && [ -z "$out" ] && as_user "timeout 10 $S" 2>&1 | grep -q "^Usage: deneb.sh PATH"'
check "A regular file is reported with its number of lines" bash -c '[ -s "$E/one" ] && [ "$(as_user "timeout 10 $S $D/data/stars.txt")" = "$(cat "$E/one")" ]'
check "Several arguments give one line each in the order given, and a missing path gives exit code 1" bash -c 'out="$(as_user "timeout 10 $S $D/data/charts $D/data/nowhere $D/data/empty.txt")"; rc=$?; [ "$rc" = 1 ] && [ "$out" = "$(cat "$E/mixed")" ]'
check "The exit code is 0 when every argument exists" bash -c '[ -f "$S" ] && as_user "timeout 10 $S $D/data/stars.txt $D/data/charts"'
check "A path that contains a space is handled as one argument" bash -c '[ -s "$E/space" ] && [ "$(as_user "timeout 10 $S \"$D/data/north pole.txt\"")" = "$(cat "$E/space")" ]'
