#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-logs-01
F=/opt/cka/ts-logs-01/auth-errors.log

check "File /opt/cka/ts-logs-01/auth-errors.log exists and is not empty" test -s "$F"
check "The file contains no line from container proxy" bash -c "test -s $F && ! grep -q upstream_timeout $F"
check "The file contains exactly the 4 ERROR lines of container auth, in log order" bash -c "[ \"\$(grep -c . $F)\" -eq 4 ] && diff <(kubectl -n $NS logs gateway -c auth | grep ERROR) <(grep . $F)"
