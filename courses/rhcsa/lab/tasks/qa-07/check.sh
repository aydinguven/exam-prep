#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export S=/usr/local/bin/oder-kind
export D=/opt/rhcsa/qa-07

check "/usr/local/bin/oder-kind can be executed by any user" bash -c '[ -f "$S" ] && sudo -u "$LAB_USER" test -x "$S" && sudo -u nobody test -x "$S"'
check "Without arguments it prints the usage line to standard error and exits with 2" bash -c 'err="$(timeout 10 sudo -u "$LAB_USER" "$S" 2>&1 >/dev/null </dev/null)"; rc=$?; [ "$rc" -eq 2 ] && [ "$err" = "Usage: oder-kind PATH..." ]'
check "It prints file, directory or missing for each argument, in the order given" bash -c 'out="$(timeout 10 sudo -u "$LAB_USER" "$S" "$D/archive" "$D/nothing" "$D/report.txt" /etc/hosts 2>/dev/null </dev/null)"; [ "$out" = "$(printf "%s directory\n%s missing\n%s file\n/etc/hosts file" "$D/archive" "$D/nothing" "$D/report.txt")" ]'
check "It exits with 0 when everything exists and with 1 when something is missing" bash -c '[ -x "$S" ] || exit 1; timeout 10 sudo -u "$LAB_USER" "$S" "$D/report.txt" "$D/archive" >/dev/null 2>&1 </dev/null; a=$?; timeout 10 sudo -u "$LAB_USER" "$S" "$D/report.txt" "$D/nothing" >/dev/null 2>&1 </dev/null; b=$?; [ "$a" -eq 0 ] && [ "$b" -eq 1 ]'
