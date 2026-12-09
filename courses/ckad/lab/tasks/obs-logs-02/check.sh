#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-logs-02
DIR=/opt/ckad/obs-logs-02

check "fatal.log contains only the FATAL line written by the previous container instance" bash -c "[ \"\$(sed 's/[[:space:]]*\$//' $DIR/fatal.log | grep .)\" = 'FATAL batch aborted: clearing house rejected the file, code=CH-4417' ]"
check "quotes-tail.log contains no line from another workload and no prefix" bash -c "[ -s $DIR/quotes-tail.log ] && [ \"\$(grep . $DIR/quotes-tail.log | grep -vc '^quote seq=')\" = '0' ]"
check "quotes-tail.log contains 30 lines, the last 15 of each Pod labelled app=quotes" bash -c "diff <(kubectl -n $NS logs -l app=quotes --tail=15 | sort) <(grep . $DIR/quotes-tail.log | sort) && [ \"\$(grep -c . $DIR/quotes-tail.log)\" = '30' ]"
