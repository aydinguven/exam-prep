#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/sh-scripts-02
export E=/root/rhcsa-backup/sh-scripts-02
export S=/opt/rhcsa/sh-scripts-02/antares.sh

check "antares.sh exists and the lab user can execute it" bash -c '[ -f "$S" ] && as_user "test -x $S"'
check "Without arguments it prints a usage line on standard error only and exits with 2" bash -c 'out="$(as_user "timeout 10 $S" 2>/dev/null)"; rc=$?; [ "$rc" = 2 ] && [ -z "$out" ] && as_user "timeout 10 $S" 2>&1 | grep -q "^Usage: antares.sh FILE"'
check "A file that cannot be read gives an error on standard error only and exit code 3" bash -c 'out="$(as_user "timeout 10 $S $D/antares-absent.txt" 2>/dev/null)"; rc=$?; [ "$rc" = 3 ] && [ -z "$out" ] && as_user "timeout 10 $S $D/antares-absent.txt" 2>&1 | grep -q "^Error: cannot read $D/antares-absent.txt"'
check "For crew.txt it prints the UID and shell of each account, the missing name and the summary, and exits with 0" bash -c '[ -s "$E/crew" ] && out="$(as_user "timeout 10 $S $D/crew.txt")" && [ "$out" = "$(cat "$E/crew")" ]'
check "For strangers.txt it reports every name as missing and the summary found=0 missing=2" bash -c '[ -s "$E/strangers" ] && out="$(as_user "timeout 10 $S $D/strangers.txt")" && [ "$out" = "$(cat "$E/strangers")" ]'
