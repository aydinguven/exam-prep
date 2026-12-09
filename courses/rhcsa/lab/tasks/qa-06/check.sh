#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export S=/usr/local/bin/ebro-count

check "/usr/local/bin/ebro-count can be executed by any user" bash -c '[ -f "$S" ] && sudo -u "$LAB_USER" test -x "$S" && sudo -u nobody test -x "$S"'
check "With no argument or two arguments it prints the usage line to standard error and exits with 2" bash -c 'err="$(timeout 10 sudo -u "$LAB_USER" "$S" 2>&1 >/dev/null </dev/null)"; rc=$?; [ "$rc" -eq 2 ] && [ "$err" = "Usage: ebro-count DIRECTORY" ] || exit 1; err="$(timeout 10 sudo -u "$LAB_USER" "$S" /etc /tmp 2>&1 >/dev/null </dev/null)"; rc=$?; [ "$rc" -eq 2 ] && [ "$err" = "Usage: ebro-count DIRECTORY" ]'
check "For /opt/rhcsa/qa-06/samples it prints the three counts and total 19" bash -c 'out="$(timeout 10 sudo -u "$LAB_USER" "$S" /opt/rhcsa/qa-06/samples 2>/dev/null </dev/null)"; rc=$?; [ "$rc" -eq 0 ] && [ "$out" = "$(printf "north.log 12\nsouth.log 0\nwest.log 7\ntotal 19")" ]'
check "For another directory it prints the right counts and total" bash -c 'd="$(mktemp -d)"; chmod 755 "$d"; printf "a\nb\n" >"$d/one.log"; printf "x\n" >"$d/two.log"; printf "y\ny\ny\n" >"$d/skip.txt"; out="$(timeout 10 sudo -u "$LAB_USER" "$S" "$d" 2>/dev/null </dev/null)"; rm -rf "$d"; [ "$out" = "$(printf "one.log 2\ntwo.log 1\ntotal 3")" ]'
