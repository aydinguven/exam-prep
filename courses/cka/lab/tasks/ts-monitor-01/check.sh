#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
F=/opt/cka/ts-monitor-01/top-cpu.txt

check "File /opt/cka/ts-monitor-01/top-cpu.txt exists and is not empty" test -s "$F"
check "The file contains a single Pod name and nothing else" bash -c "[ \"\$(wc -w < $F)\" -eq 1 ]"
check "The name is the tier=render Pod with the highest CPU usage" bash -c "[ \"\$(tr -d '[:space:]' < $F)\" = render-north ]"
