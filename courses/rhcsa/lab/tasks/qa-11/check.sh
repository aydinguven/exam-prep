#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export F=/opt/rhcsa/qa-11/rhone-errors.log

check "rhone-errors.log holds the rhone entries of priority err and above" bash -c 'grep -q "code R1" "$F" && grep -q "code R2" "$F" && grep -q "code R3" "$F"'
check "rhone-errors.log holds no entry of a lower priority" bash -c '[ -s "$F" ] && grep -q "code R" "$F" && ! grep -Eq "reading ok|rising slowly" "$F"'
check "The copy in /opt/rhcsa/qa-11/inbox on w1 is identical to the file on cp1" bash -c '[ -s "$F" ] && a="$(sha256sum <"$F")" && b="$(on_node w1 "sha256sum </opt/rhcsa/qa-11/inbox/rhone-errors.log")" && [ -n "$b" ] && [ "$a" = "$b" ]'
